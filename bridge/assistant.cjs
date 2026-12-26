const { spawn } = require("node:child_process");
const path = require("node:path");
const fs = require("node:fs");

const helper = path.resolve(__dirname, "../../MacOS/Assistant");

function apple(input, mode, signal) {
  return new Promise((resolve) => {
    const child = spawn(helper, [mode], { signal, timeout: 60000, stdio: ["pipe", "pipe", "ignore"] });
    const output = [];
    child.stdout.on("data", (chunk) => output.push(chunk));
    child.stdin.on("error", () => {});
    child.on("error", () => resolve({ error: "The local assistant is unavailable." }));
    child.once("close", (code) => {
      const text = Buffer.concat(output).toString().trim();
      if (code === 0 && text) return resolve({ text });
      if (mode === "ocr") return resolve({ error: "No readable text was found." });
      resolve({ error: code === 2 ? "Enable Apple Intelligence or use Ollama." : "Couldn’t answer on device. Try a shorter question." });
    });
    child.stdin.end(input);
  });
}

async function ask({ provider, prompt }, signal, env = process.env, send = fetch) {
  if (typeof prompt !== "string" || !prompt.trim() || prompt.length > 16000) return { error: "Enter a question of up to 16,000 characters." };
  const headers = { "Content-Type": "application/json" };
  let url, body;
  if (provider === "apple") {
    if (process.platform === "darwin" && fs.existsSync(helper)) return apple(prompt, "ask", signal);
    return { error: "Use the macOS app bundle for Apple Intelligence." };
  } else if (provider === "ollama") {
    url = "http://127.0.0.1:11434/api/generate";
    const model = env.BLOODCAST_OLLAMA_MODEL || "llama3.2";
    if (/cloud/i.test(model)) return { error: "Choose a local Ollama model." };
    body = { model, prompt, stream: false, options: { num_predict: 768 } };
  } else if (provider === "openai") {
    if (!env.BLOODCAST_OPENAI_KEY) return { error: "Set BLOODCAST_OPENAI_KEY and relaunch Bloodcast." };
    url = "https://api.openai.com/v1/responses";
    headers.Authorization = `Bearer ${env.BLOODCAST_OPENAI_KEY}`;
    body = { model: env.BLOODCAST_OPENAI_MODEL || "gpt-4.1-mini", input: prompt, store: false, max_output_tokens: 1024 };
  } else if (provider === "anthropic") {
    if (!env.BLOODCAST_ANTHROPIC_KEY) return { error: "Set BLOODCAST_ANTHROPIC_KEY and relaunch Bloodcast." };
    url = "https://api.anthropic.com/v1/messages";
    headers["x-api-key"] = env.BLOODCAST_ANTHROPIC_KEY;
    headers["anthropic-version"] = "2023-06-01";
    body = { model: env.BLOODCAST_ANTHROPIC_MODEL || "claude-sonnet-4-6", messages: [{ role: "user", content: prompt }], max_tokens: 1024 };
  } else return { error: "Unknown AI provider." };
  try {
    const response = await send(url, { method: "POST", redirect: "error", headers, body: JSON.stringify(body), signal });
    if (!response.ok) return { error: `Request failed (${response.status}). Check the selected model and credentials.` };
    const result = await response.json();
    const text = result.response ?? result.content?.map((p) => p.text).join("\n") ??
      result.output?.flatMap((p) => p.content ?? []).map((c) => c.text).join("\n");
    return text ? { text: text.slice(0, 48000) } : { error: "No answer returned." };
  } catch {
    return { error: provider === "ollama" ? "Start Ollama on port 11434 and install your local model." : "The request timed out or the service is unavailable." };
  }
}

async function recognize(request, signal) {
  if (process.platform === "darwin" && fs.existsSync(helper)) return apple(Buffer.from(request.png, "base64"), "ocr", signal);
  return require("./ocr.cjs").ocr(request);
}

module.exports = { ask, recognize };
