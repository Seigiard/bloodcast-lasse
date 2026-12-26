const path = require("node:path");

// Set BRIDGE to a compiled bridge to run these tests against it.
const [command, ...entry] = process.env.BRIDGE ? [process.env.BRIDGE] : [process.execPath, path.resolve(__dirname, "../bridge.cjs")];
const bundled = path.resolve(__dirname, "../store");

module.exports = { command, args: (root, state) => [...entry, root, state, bundled], worker: [...entry, "worker"] };
