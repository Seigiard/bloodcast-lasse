const path = require("node:path");
const { createRequire } = require("node:module");
const fs = require("node:fs");
const setup = require("./state.cjs");
const native = require("./native.cjs");

async function bundle(entry) {
  const { success, outputs } = await Bun.build({
    entrypoints: [entry],
    target: "node",
    format: "cjs",
    external: ["@raycast/api", "react", "react/*"],
    throw: false,
  });
  if (!success) throw new Error("Bundle failed.");
  return outputs[0].text();
}

const wrap = (text) => new Function("require", "module", "exports", "__filename", "__dirname", text);

async function compile(entry, built) {
  if (built) {
    try {
      return wrap(fs.readFileSync(entry, "utf8"));
    } catch (error) {
      if (!(error instanceof SyntaxError)) throw error;
    }
  }
  return wrap(await bundle(entry));
}

async function load(entry, api, built) {
  const local = createRequire(entry);
  const provided = {
    "@raycast/api": api, react: require("react"), "react/jsx-runtime": require("react/jsx-runtime"),
    "react/jsx-dev-runtime": require("react/jsx-dev-runtime"), "react/compiler-runtime": require("react/compiler-runtime"),
  };
  // Packages an extension ships in node_modules ask for these too.
  Bun.plugin({
    name: "raycast",
    setup(build) {
      for (const [id, value] of Object.entries(provided)) {
        build.module(id, () => ({ loader: "object", exports: { ...value, default: value } }));
      }
    },
  });
  const resolve = (id) => Object.hasOwn(provided, id) ? provided[id] : local(id);
  resolve.resolve = local.resolve;
  const source = await compile(entry, built);
  const mod = { exports: {} };
  source(resolve, mod, mod.exports, entry, path.dirname(entry));
  return mod.exports.default ?? mod.exports;
}

const shortcuts = Object.fromEntries(Object.entries({
  Copy: "cmd shift c", CopyDeeplink: "cmd shift c", CopyName: "cmd shift .", CopyPath: "cmd shift ,", Save: "cmd s",
  Duplicate: "cmd d", Edit: "cmd e", MoveDown: "cmd shift arrowDown", MoveUp: "cmd shift arrowUp", New: "cmd n",
  Open: "cmd o", OpenWith: "cmd shift o", Pin: "cmd shift p", Refresh: "cmd r", Remove: "ctrl x",
  RemoveAll: "ctrl shift x", ToggleQuickLook: "cmd y",
}).map(([name, keys]) => {
  const modifiers = keys.split(" ");
  return [name, { key: modifiers.pop(), modifiers }];
}));

const missing = (message) => async () => { throw new Error(message); };
const unsupported = {
  getSelectedText: missing("Unable to get selected text."),
  getSelectedFinderItems: missing("Unable to get selected Finder items."),
  getFrontmostApplication: missing("Unable to get the frontmost application."),
  getDefaultApplication: missing("Unable to get the default application."),
  launchCommand: missing("Launching other commands isn’t supported."),
  getApplications: async () => [],
  updateCommandMetadata: async () => {},
  captureException() {},
  AI: { ask: missing("Raycast AI isn’t available."), Model: {}, Creativity: {} },
};

function fail(error = "Extension command failed.") {
  process.send({ error, done: true });
}

async function start(context) {
  const { args, command, manifest, assets, state, entry } = context;
  if (context.release && !require("./releases.cjs").inspect(context.dir, context.folder).managed) {
    return fail("This release has changed. Review it before running.");
  }
  const storage = setup(context);
  if (!storage) return fail("Set the required preferences before running this command.");
  if (!context.configure && command.arguments?.some(({ name, required }) => required && [undefined, null, ""].includes(args[name]))) {
    return fail("This command requires arguments.");
  }
  const environment = {
    assetsPath: assets, supportPath: state, commandName: command.name,
    extensionName: manifest.name ?? context.folder, commandMode: command.mode,
    isDevelopment: false, theme: context.light ? "light" : "dark", appearance: context.light ? "light" : "dark", launchType: "userInitiated",
    canAccess: () => false, raycastVersion: "0.0.0",
  };
  const props = { arguments: args, launchType: environment.launchType };
  let answer;
  let returned;
  process.on("message", ({ op, accepted, url }) => {
    if (op === "confirm") answer?.(accepted === true);
    if (op === "auth") returned?.(url);
  });
  function signIn(url, scheme) {
    returned?.("");
    return new Promise((resolve) => {
      returned = resolve;
      process.send({ topic: "auth", text: url, style: scheme });
    });
  }
  let message = "";
  let style;
  let live;
  const notify = (text, kind) => {
    if (views) return views.notify(text, kind);
    message = text;
    style = kind;
    clearTimeout(live);
    live = setTimeout(() => process.send({ topic: "toast", message, style }), 100);
  };
  class Toast {
    static Style = { Success: "SUCCESS", Failure: "FAILURE", Animated: "ANIMATED" };
    constructor(options) { Object.assign(this, options); }
    async show() {
      this.visible = true;
      notify([this.title, this.message].filter(Boolean).join(": "), String(this.style ?? "success").toLowerCase());
    }
    async hide() {
      this.visible = false;
      notify("", "hidden");
    }
    set style(value) { this._style = value; if (this.visible) this.show(); }
    get style() { return this._style; }
    set title(value) { this._title = value; if (this.visible) this.show(); }
    get title() { return this._title; }
    set message(value) { this._message = value; if (this.visible) this.show(); }
    get message() { return this._message; }
  }
  const api = {
    ...unsupported,
    ...storage,
    ...native,
    OAuth: require("./oauth.cjs")(native.open, (active) => process.send({ topic: active ? "auth-open" : "auth-close" }), {
      account: context.remember ? context.folder : undefined,
      signIn: process.platform === "darwin" && context.remember ? signIn : undefined,
    }),
    copyTextToClipboard: native.Clipboard.copy,
    pasteText: native.Clipboard.paste,
    readTextFromClipboard: native.Clipboard.readText,
    clearClipboard: native.Clipboard.clear,
    environment,
    Icon: new Proxy({}, { get: (_, key) => `raycast://icons/${String(key)}` }),
    Color: Object.fromEntries(["Blue", "Green", "Magenta", "Orange", "Purple", "Red", "Yellow", "PrimaryText", "SecondaryText"]
      .map((name) => [name, `raycast-${name.replace(/(?<=.)[A-Z]/g, "-$&").toLowerCase()}`])),
    Image: { Mask: { Circle: "circle", RoundedRectangle: "roundedRectangle" } },
    Keyboard: { Shortcut: { Common: shortcuts } },
    Alert: { ActionStyle: { Default: "default", Cancel: "cancel", Destructive: "destructive" } },
    LaunchType: { UserInitiated: environment.launchType, Background: "background" },
    showHUD: async (title) => notify(String(title)),
    Toast,
    async showToast(style, title, description) {
      const toast = new Toast(typeof style === "object" ? style : { style, title, message: description });
      await toast.show();
      return toast;
    },
    closeMainWindow: async () => {},
    popToRoot: async () => {},
    async confirmAlert({ title, message = "", primaryAction, dismissAction }) {
      process.send({
        topic: "confirm", title: String(title), message: String(message),
        text: primaryAction?.title ?? "Confirm", style: primaryAction?.style,
      });
      const accepted = await new Promise((resolve) => { answer = resolve; });
      (accepted ? primaryAction : dismissAction)?.onAction?.();
      return accepted;
    },
  };
  const createViews = () => require("./views.cjs")(api, process.send.bind(process), fail);
  let views = command.mode === "view" || context.configure ? createViews() : null;
  function preferences() {
    return require("./preferences.cjs").configure(context, api);
  }
  if (context.configure) return views.start(preferences(), {});
  api.openExtensionPreferences = api.openCommandPreferences = async () => {
    if (views) views.push(require("react").createElement(preferences()));
    else {
      views = createViews();
      views.start(preferences(), {});
    }
  };
  let Command;
  try {
    Command = await load(entry, api, context.release);
  } catch {
    return fail("Could not load command. Check its source, dependencies and supported APIs.");
  }
  if (views) return views.start(Command, props);
  await Command(props);
  clearTimeout(live);
  if (!views) process.send({ message, style: style === "animated" ? undefined : style, done: true });
}

process.once("message", (context) => start(context).catch((error) =>
  fail(/^Authorization (cancelled|declined)/.test(error?.message) ? "Sign-in was cancelled." : undefined)));
process.on("disconnect", () => process.exit());
