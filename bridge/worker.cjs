const path = require("node:path");
const { createRequire } = require("node:module");
const fs = require("node:fs");
const setup = require("./state.cjs");
const native = require("./native.cjs");

function bundle(entry) {
  const { outputFiles } = require("esbuild").buildSync({
    entryPoints: [entry],
    bundle: true,
    platform: "node",
    target: "node22",
    format: "cjs",
    jsx: "automatic",
    external: ["@raycast/api", "react"],
    write: false,
    logLevel: "silent",
  });
  return outputFiles[0].text;
}

const wrap = (text) => new Function("require", "module", "exports", "__filename", "__dirname", text);

function compile(entry, built) {
  if (built) {
    try {
      return wrap(fs.readFileSync(entry, "utf8"));
    } catch (error) {
      if (!(error instanceof SyntaxError)) throw error;
    }
  }
  return wrap(bundle(entry));
}

function load(entry, api, built) {
  const local = createRequire(entry);
  function resolve(id) {
    if (id === "@raycast/api") return api;
    if (id === "react" || id.startsWith("react/")) return require(id);
    return local(id);
  }
  resolve.resolve = local.resolve;
  const source = compile(entry, built);
  const mod = { exports: {} };
  source(resolve, mod, mod.exports, entry, path.dirname(entry));
  return mod.exports.default ?? mod.exports;
}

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
    isDevelopment: false, theme: "dark", launchType: "userInitiated",
    canAccess: () => false, raycastVersion: "0.0.0",
  };
  const props = { arguments: args, launchType: environment.launchType };
  let message = "";
  const notify = (text) => {
    if (views) views.notify(text);
    else message = text;
  };
  class Toast {
    static Style = { Success: "SUCCESS", Failure: "FAILURE", Animated: "ANIMATED" };
    constructor(options) { Object.assign(this, options); }
    async show() {
      this.visible = true;
      notify([this.title, this.message].filter(Boolean).join(": "));
    }
    async hide() {
      this.visible = false;
      notify("");
    }
    set title(value) { this._title = value; if (this.visible) this.show(); }
    get title() { return this._title; }
    set message(value) { this._message = value; if (this.visible) this.show(); }
    get message() { return this._message; }
  }
  const api = {
    ...storage,
    ...native,
    OAuth: require("./oauth.cjs")(native.open, (active) => process.send({ topic: active ? "auth-open" : "auth-close" })),
    copyTextToClipboard: native.Clipboard.copy,
    pasteText: native.Clipboard.paste,
    readTextFromClipboard: native.Clipboard.readText,
    clearClipboard: native.Clipboard.clear,
    environment,
    Icon: new Proxy({}, { get: (_, key) => `raycast://icons/${String(key)}` }),
    Color: new Proxy({}, { get: (_, key) => String(key) }),
    Image: { Mask: { Circle: "circle", RoundedRectangle: "roundedRectangle" } },
    Keyboard: { Shortcut: { Common: {} } },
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
    confirmAlert: async () => false,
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
    Command = load(entry, api, context.release);
  } catch {
    return fail("Could not load command. Check its source, dependencies and supported APIs.");
  }
  if (views) return views.start(Command, props);
  await Command(props);
  if (!views) process.send({ message, done: true });
}

process.once("message", (context) => start(context).catch(() => fail()));
process.on("disconnect", () => process.exit());
