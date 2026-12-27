const { fork } = require("node:child_process");
const path = require("node:path");
const readline = require("node:readline");
const { catalog } = require("./catalog.cjs");

if (process.argv.length < 4) {
  console.error("Usage: bun bridge/bridge.cjs <extensions-root> <state-dir> [bundled-store]");
  process.exit(1);
}
const [root, state, bundled] = process.argv.slice(2).map((arg) => path.resolve(arg));
const input = readline.createInterface({ input: process.stdin, crlfDelay: Infinity });
let active;
let assistant;
const { ask } = require("./assistant.cjs");
const releases = require("./releases.cjs");
const market = require("./marketplace.cjs").marketplace(root, state, reply, releases);

function reply(response) {
  process.stdout.write(`${JSON.stringify(response)}\n`);
}

function stop() {
  const child = active;
  active = undefined;
  child?.kill("SIGKILL");
}

function run(request) {
  stop();
  const command = catalog(root).get(request.id);
  if (!command) return reply({ error: "Command not found.", done: true });
  const env = { ...process.env, NODE_ENV: "production" };
  delete env.BLOODCAST_OPENAI_KEY;
  delete env.BLOODCAST_ANTHROPIC_KEY;
  const child = fork(process.argv[1], ["worker"], {
    cwd: command.dir,
    stdio: ["ignore", "ignore", "ignore", "ipc"],
    env,
  });
  active = child;
  child.pending = true;
  child.on("message", (result) => {
    if (child !== active) return;
    if (["toast", "detail", "confirm", "auth", "auth-open", "auth-close", "copy-file", "paste-file"].includes(result.topic)) return reply(result);
    child.pending = false;
    reply(result);
    if (result.done || input.closed) stop();
  });
  function failed() {
    if (child !== active) return;
    stop();
    reply({ error: "Extension process stopped unexpectedly.", done: true });
  }
  child.on("error", failed);
  child.on("exit", failed);
  child.send({ ...command, state: path.join(state, command.folder), args: request.args ?? {}, configure: request.configure === true, light: request.light === true, remember: true });
}

input.on("line", (line) => {
  try {
    const request = JSON.parse(line);
    switch (request.op) {
      case "vault-load":
      case "vault-clear":
      case "vault-save":
        return reply({ topic: request.op, ...require("./vault.cjs").vault(state, request) });
      case "ask": {
        assistant?.abort();
        const controller = new AbortController();
        assistant = controller;
        const signal = AbortSignal.any([controller.signal, AbortSignal.timeout(60000)]);
        ask(request, signal).then((result) => {
          if (!controller.signal.aborted) reply({ ...result, topic: "answer", seq: request.seq });
        }).catch(() => reply({ topic: "answer", seq: request.seq, error: "Assistant failed." }));
        return;
      }
      case "cancel-ask":
        assistant?.abort();
        return;
      case "ocr":
        require("./ocr.cjs").ocr(request)
          .then((result) => reply({ ...result, topic: "ocr" }))
          .catch(() => reply({ topic: "ocr", error: "Text recognition failed." }));
        return;
      case "list":
        return reply({ items: Array.from(catalog(root).values(), ({ item }) => item) });
      case "market":
        return market.search(request);
      case "market-images":
        return market.images(request);
      case "market-stop":
        return market.stop();
      case "remote-install":
      case "remote-uninstall":
        return market.change(request);
      case "store":
      case "install":
      case "uninstall":
        return Promise.resolve().then(() => require("./store.cjs").store(root, request, bundled))
          .then((result) => {
            const installed = releases.installed(root);
            market.sync(installed);
            const ids = new Set(installed.map(item => item.id));
            const items = result.items.filter(item => !ids.has(item.id)).concat(installed);
            reply({ ...result, items, topic: "store" });
          })
          .catch(() => reply({ topic: "store", error: "Couldn’t read the extension store." }));
      case "run":
        return run(request);
      case "close":
        stop();
        return reply({ done: true });
      case "select":
      case "more":
      case "confirm":
      case "auth":
        active?.send(request);
        return;
      case "search":
      case "action":
      case "field":
      case "submit":
      case "choose":
      case "back":
        if (!active) return reply({ done: true });
        active.pending = true;
        return active.send(request);
      default:
        reply({ error: "Unknown operation." });
    }
  } catch {
    reply({ error: "Unable to process request." });
  }
});

input.on("close", () => {
  market.stop();
  if (active?.pending) setTimeout(stop, 5000).unref();
  else stop();
});
process.on("exit", stop);
