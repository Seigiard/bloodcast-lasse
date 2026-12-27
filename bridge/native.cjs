const { spawn } = require("node:child_process");
const fs = require("node:fs");
const path = require("node:path");
const { fileURLToPath, pathToFileURL } = require("node:url");

const mac = process.platform === "darwin";
const windows = process.platform === "win32";

function invoke(program, args, input, read = false) {
  return new Promise((resolve, reject) => {
    const child = spawn(program, args, {
      timeout: 15000,
      stdio: [input === undefined ? "ignore" : "pipe", read ? "pipe" : "ignore", read ? "pipe" : "ignore"],
    });
    let output = "";
    let error = "";
    child.stdout?.setEncoding("utf8").on("data", (data) => { output += data; });
    child.stderr?.setEncoding("utf8").on("data", (data) => { error += data; });
    child.on("error", () => reject(new Error(`${program} unavailable`)));
    child.on("close", (code) => {
      if (code === 0) resolve(output);
      else if (read && /target .* not available|nothing is copied|no selection/i.test(error)) resolve(undefined);
      else reject(new Error(`${program} failed`));
    });
    child.stdin?.on("error", reject).end(input);
  });
}

async function clipboard(input) {
  const read = input === undefined;
  if (mac) return invoke(read ? "pbpaste" : "pbcopy", [], input, read);
  if (windows) {
    const script = read
      ? "[Console]::OutputEncoding = [Text.UTF8Encoding]::new($false); [Console]::Write((Get-Clipboard -Raw))"
      : "[Console]::InputEncoding = [Text.Encoding]::UTF8; Set-Clipboard -Value ([Console]::In.ReadToEnd())";
    return invoke("powershell.exe", ["-NoProfile", "-NonInteractive", "-Command", script], input, read);
  }
  if (process.env.WAYLAND_DISPLAY) {
    return invoke(read ? "wl-paste" : "wl-copy", read ? ["--no-newline"] : [], input, read);
  }
  return invoke("xclip", ["-selection", "clipboard", read ? "-out" : "-in"], input, read);
}

// The launcher puts files on the clipboard, the way it does for its own history.
function sendFile(topic, file) {
  const found = path.resolve(/^file:/.test(file) ? fileURLToPath(file) : String(file));
  if (found.includes("\n") || !fs.existsSync(found)) throw new Error("File not found.");
  process.send({ topic, text: found });
}

async function selection() {
  if (process.platform !== "linux") return undefined;
  return process.env.WAYLAND_DISPLAY ? invoke("wl-paste", ["--primary", "--no-newline"], undefined, true)
    : invoke("xclip", ["-selection", "primary", "-out"], undefined, true);
}

const Clipboard = {
  async copy(content, options) {
    if (options?.concealed || options?.transient) throw new Error("Concealed clipboard not supported.");
    if (content?.file) return sendFile("copy-file", content.file);
    const text = ["string", "number"].includes(typeof content) ? String(content) : content?.text;
    if (typeof text !== "string") throw new Error("Only text and files can be copied.");
    await clipboard(text);
  },
  async readText() { return clipboard(); },
  async read() { return { text: await clipboard() }; },
  async clear() { await clipboard(""); },
  async paste(content) {
    if (content?.file) return sendFile("paste-file", content.file);
    const text = ["string", "number"].includes(typeof content) ? String(content) : content?.text;
    if (typeof text !== "string" || !text || text.length > 1048576) throw new Error("Expected clipboard text.");
    process.send({ topic: "paste", text });
  },
};

// Match the launcher's two-level scan, including Safari's hidden symlink.
// NSWorkspace handles file and URL associations independently of those roots.
const applicationQuery = String.raw`
ObjC.import("AppKit");
function run() {
  const input = $.NSFileHandle.fileHandleWithStandardInput.readDataToEndOfFile;
  const fm = $.NSFileManager.defaultManager;
  const urls = [];
  const value = JSON.parse($.NSString.alloc.initWithDataEncoding(input, $.NSUTF8StringEncoding).js);
  if (value) {
    const target = $.NSURL.URLWithString(value);
    if (target.isNil()) return "[]";
    const handlers = $.NSWorkspace.sharedWorkspace.URLsForApplicationsToOpenURL(target);
    for (let i = 0; i < handlers.count; i++) urls.push(handlers.objectAtIndex(i));
  } else {
    urls.push($.NSURL.fileURLWithPath("/System/Library/CoreServices/Finder.app"));
    const roots = [$.NSHomeDirectory().js + "/Applications", "/Applications",
      "/System/Applications", "/System/Library/CoreServices/Applications"];
    for (const dir of roots) {
      const entries = fm.enumeratorAtURLIncludingPropertiesForKeysOptionsErrorHandler(
        $.NSURL.fileURLWithPath(dir), [], 0, $());
      while (true) {
        const url = entries.nextObject;
        if (url.isNil()) break;
        const name = url.lastPathComponent.js;
        const app = /\.app$/i.test(name);
        if (app || entries.level >= 2 || name.startsWith(".")) entries.skipDescendants;
        if (app && !name.startsWith(".")) urls.push(url);
      }
    }
  }
  const apps = [];
  for (const url of urls) {
    const bundle = $.NSBundle.bundleWithURL(url);
    if (bundle.isNil()) continue;
    const path = url.path.js;
    const name = bundle.infoDictionary.objectForKey("CFBundleDisplayName").js ||
      bundle.infoDictionary.objectForKey("CFBundleName").js || url.lastPathComponent.stringByDeletingPathExtension.js;
    const localizedName = fm.displayNameAtPath(path).js.replace(/\.app$/i, "");
    apps.push({name, path, bundleId: bundle.bundleIdentifier.js, localizedName});
  }
  return JSON.stringify(apps);
}
`;

async function getApplications(target) {
  if (!mac) return [];
  let url = "";
  if (target !== undefined) {
    const value = String(target);
    url = /^[a-z][a-z0-9+.-]*:/i.test(value) ? new URL(value).href : pathToFileURL(value).href;
  }
  // URLs can contain secrets. Keep them out of the process list.
  return JSON.parse(await invoke("/usr/bin/osascript", ["-l", "JavaScript", "-e", applicationQuery], JSON.stringify(url), true));
}

async function open(target, application) {
  if (typeof target !== "string" || !target || target.startsWith("-")) throw new Error("Invalid target.");
  if (mac) {
    const name = typeof application === "string" ? application : application?.path;
    await invoke("open", name ? ["-a", name, "--", target] : ["--", target]);
  } else if (windows) {
    if (target.startsWith("/")) throw new Error("Invalid Windows target.");
    await invoke("explorer.exe", [target]);
  } else {
    await invoke("xdg-open", [target]);
  }
}

async function showInFinder(file) {
  if (mac) await invoke("open", ["-R", "--", file]);
  else if (windows) await invoke("explorer.exe", [`/select,${path.resolve(file)}`]);
  else await open(path.dirname(path.resolve(file)));
}

async function trash(paths) {
  const files = [paths].flat().map((file) => path.resolve(String(file)));
  if (!files.length) return;
  if (windows) throw new Error("Trash is not supported.");
  await invoke(mac ? "/usr/bin/trash" : "gio", mac ? files : ["trash", "--", ...files]);
}

module.exports = { Clipboard, getApplications, open, selection, showInFinder, trash };
