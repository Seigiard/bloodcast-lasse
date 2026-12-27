const { spawn } = require("node:child_process");
const fs = require("node:fs");
const path = require("node:path");
const { fileURLToPath } = require("node:url");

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

module.exports = { Clipboard, open, selection, showInFinder, trash };
