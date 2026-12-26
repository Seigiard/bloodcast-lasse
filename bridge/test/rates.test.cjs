const test = require("node:test");
const assert = require("node:assert/strict");
const fs = require("node:fs");
const os = require("node:os");
const path = require("node:path");
const { parseRates, updateRates } = require("../rates.cjs");

const daily = `<Cube><Cube time='2026-12-24'>
  <Cube currency='DKK' rate='7.4748'/>
  <Cube currency='USD' rate='1.0695'/>
  <Cube currency='GBP' rate='0.83718'/>
</Cube></Cube>`;

test("reads one complete ECB daily release", () => {
  assert.deepEqual(parseRates(daily), {
    date: "2026-12-24",
    quotes: [
      { code: "DKK", per_euro: 7.4748 },
      { code: "USD", per_euro: 1.0695 },
      { code: "GBP", per_euro: 0.83718 },
    ],
  });
  for (const input of [daily + daily, daily.replace("12-24", "02-30"), daily.replace("USD", "CAD"),
    daily.replace("DKK", "USD"), daily.replace("7.4748", "0"), daily.replace("1.0695", "NaN")]) {
    assert.throws(() => parseRates(input));
  }
});

test("a failed refresh leaves the saved rates intact", async (t) => {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), "bloodcast-rates-"));
  t.after(() => fs.rmSync(dir, { recursive: true, force: true }));
  const fetch = t.mock.method(global, "fetch", async () => new Response(daily));
  assert.equal(await updateRates(dir), "2026-12-24");
  for (const response of [new Response("unavailable", { status: 503 }), new Response("<html>"), new Response("x".repeat(65537))]) {
    fetch.mock.mockImplementationOnce(async () => response);
    await assert.rejects(updateRates(dir));
  }
  assert.deepEqual(fs.readdirSync(dir), ["rates.json"]);
  assert.deepEqual(JSON.parse(fs.readFileSync(path.join(dir, "rates.json"))), parseRates(daily));
});
