const fs = require("node:fs");
const path = require("node:path");
const { randomUUID } = require("node:crypto");

const feed = "https://www.ecb.europa.eu/stats/eurofxref/eurofxref-daily.xml";

function parseRates(xml) {
  const days = [...xml.matchAll(/<Cube\s+time=["'](\d{4}-\d\d-\d\d)["']\s*>([\s\S]*?)<\/Cube>/g)];
  if (days.length !== 1) throw new Error("Expected one ECB reference date");
  const [, date, body] = days[0];
  if (new Date(date).toISOString().slice(0, 10) !== date || date > new Date().toISOString().slice(0, 10)) {
    throw new Error("Invalid ECB reference date");
  }
  const quotes = [];
  const seen = new Set(["EUR"]);
  const rest = body.replace(/<Cube\s+currency=["']([A-Z]{3})["']\s+rate=["'](\d+(?:\.\d+)?)["']\s*\/>/g, (_, code, rate) => {
    const per_euro = Number(rate);
    if (seen.has(code) || !Number.isFinite(per_euro) || per_euro <= 0) throw new Error("Invalid ECB quote");
    seen.add(code);
    quotes.push({ code, per_euro });
    return "";
  });
  if (rest.trim() || !["DKK", "GBP", "USD"].every((code) => seen.has(code))) throw new Error("Incomplete ECB feed");
  return { date, quotes };
}

async function updateRates(dir) {
  const response = await fetch(feed, { redirect: "error", signal: AbortSignal.timeout(8000) });
  if (!response.ok) throw new Error(`ECB returned HTTP ${response.status}`);
  let xml = "";
  for await (const chunk of response.body) {
    xml += Buffer.from(chunk).toString("latin1");
    if (xml.length > 65536) throw new Error("ECB feed too large");
  }
  const rates = parseRates(xml);
  const json = JSON.stringify(rates);
  if (json.length > 8192) throw new Error("Too many ECB quotes");
  fs.mkdirSync(dir, { recursive: true });
  const target = path.join(dir, "rates.json");
  const temp = `${target}.${randomUUID()}`;
  try {
    fs.writeFileSync(temp, json, { mode: 0o600, flag: "wx" });
    fs.renameSync(temp, target);
  } finally {
    fs.rmSync(temp, { force: true });
  }
  return rates.date;
}

module.exports = { parseRates, updateRates };

if (require.main === module) {
  if (!process.argv[2]) {
    console.error("Usage: node bridge/rates.cjs <data-directory>");
    process.exitCode = 2;
  } else {
    updateRates(process.argv[2]).then(console.log).catch((error) => {
      console.error(error.message);
      process.exitCode = 1;
    });
  }
}
