const fs = require("node:fs");
const path = require("node:path");
const releases = require("./releases.cjs");

function isFile(file) {
  return fs.statSync(file, { throwIfNoEntry: false })?.isFile();
}

function iconPath(assets, icon) {
  const source = icon?.source ?? icon;
  const file = source?.light ?? source?.dark ?? source;
  if (typeof file !== "string" || !file || file.includes("\0") || file.includes("://")) return "";
  const resolved = path.resolve(assets, file);
  try {
    return isFile(resolved) ? resolved : "";
  } catch {
    return "";
  }
}

function catalog(root) {
  const commands = new Map();
  if (!fs.existsSync(root)) return commands;
  for (const folder of fs.readdirSync(root, { withFileTypes: true })) {
    if (!folder.isDirectory() || folder.name.startsWith(".")) continue;
    const dir = path.join(root, folder.name);
    const assets = path.join(dir, "assets");
    try {
      const release = Boolean(fs.lstatSync(path.join(dir, releases.receipt), { throwIfNoEntry: false }));
      const icon = release ? releases.releaseIcon : iconPath;
      if (release && !fs.lstatSync(path.join(dir, "package.json")).isFile()) continue;
      const manifest = JSON.parse(fs.readFileSync(path.join(dir, "package.json"), "utf8"));
      if (!Array.isArray(manifest.commands)) continue;
      for (const command of manifest.commands) {
        const name = command?.name;
        if (typeof name !== "string" || !/^[\w-][\w.-]*$/.test(name)) continue;
        if (!["view", "no-view"].includes(command.mode)) continue;
        const entry = release ? path.join(dir, `${name}.js`) :
          [".tsx", ".ts", ".jsx", ".js", "/index.tsx", "/index.ts", "/index.jsx", "/index.js"]
            .map((suffix) => path.join(dir, "src", name + suffix))
            .find(isFile);
        if (release && !fs.lstatSync(entry, { throwIfNoEntry: false })?.isFile()) continue;
        if (!entry) continue;
        const item = {
          id: `${folder.name}/${name}`,
          title: typeof command.title === "string" ? command.title : name,
          subtitle: typeof manifest.title === "string" ? manifest.title : folder.name,
          icon: icon(assets, command.icon) || icon(assets, manifest.icon),
          mode: command.mode,
        };
        const fields = (command.arguments ?? []).filter((arg) => arg.type === "text" && typeof arg.name === "string");
        if (fields.length) item.fields = fields.map(({ name, placeholder, required }) => ({
          name, placeholder: String(placeholder || name), required: Boolean(required),
        }));
        commands.set(item.id, { item, folder: folder.name, assets, dir, entry, manifest, command, release });
      }
    } catch {
      continue;
    }
  }
  return commands;
}

module.exports = { catalog, iconPath };
