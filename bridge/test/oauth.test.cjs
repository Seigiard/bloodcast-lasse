const assert = require("node:assert/strict");
const { createHash } = require("node:crypto");
const test = require("node:test");
const createOAuth = require("../oauth.cjs");

const options = { endpoint: "https://provider.invalid/authorize", clientId: "desktop", scope: "read" };

test("PKCE opens a browser URL, rejects bad callbacks and accepts one matching loopback response", { timeout: 5000 }, async () => {
  const responses = [];
  let opened;
  const OAuth = createOAuth(async (url) => {
    opened = new URL(url);
    const callback = new URL(opened.searchParams.get("redirect_uri"));
    const state = opened.searchParams.get("state");
    for (const query of ["?code=invalid&state=wrong", `?code=a&code=b&state=${state}`, `?code=abc&state=${state}`]) {
      const response = await fetch(callback + query);
      responses.push([response.status, await response.text()]);
    }
  });
  const client = new OAuth.PKCEClient({ providerName: "Test", redirectMethod: OAuth.RedirectMethod.Web });
  const request = await client.authorizationRequest({ ...options, extraParameters: { prompt: "select_account" } });
  assert.match(request.redirectURI, /^http:\/\/127\.0\.0\.1:\d+\/oauth\/callback$/);
  const url = new URL(request.toURL());
  assert.equal(url.searchParams.get("code_challenge"), createHash("sha256").update(request.codeVerifier).digest("base64url"));
  assert.equal(url.searchParams.get("code_challenge_method"), "S256");
  assert.equal(url.searchParams.get("prompt"), "select_account");
  assert.ok(!url.href.includes(request.codeVerifier));
  assert.deepEqual(await client.authorize(request), { authorizationCode: "abc" });
  assert.equal(opened.href, url.href);
  assert.deepEqual(responses.map(([status]) => status), [400, 400, 200]);
  assert.ok(responses.every(([, text]) => !text.includes("abc") && !text.includes(request.state)));
  await assert.rejects(client.authorize(request));
});

test("authorization rejects unsafe endpoints and redirects; denial does not leak provider errors", { timeout: 5000 }, async () => {
  let opened = 0;
  const OAuth = createOAuth(async (url) => {
    opened++;
    const params = new URL(url).searchParams;
    const response = await fetch(params.get("redirect_uri") + `?error=secret-provider-error&state=${params.get("state")}`);
    assert.ok(!(await response.text()).includes("secret-provider-error"));
  });
  const client = new OAuth.PKCEClient({ providerName: "Example" });
  await assert.rejects(client.authorizationRequest({ ...options, endpoint: "http://provider.invalid" }));
  await assert.rejects(client.authorizationRequest({ ...options, extraParameters: { client_secret: "invalid" } }));
  const request = await client.authorizationRequest(options);
  const malicious = new URL(request.toURL());
  malicious.searchParams.set("redirect_uri", "https://some.invalid/oauth");
  await assert.rejects(client.authorize({ url: malicious.href }));
  assert.equal(opened, 0);
  const next = await client.authorizationRequest(options);
  await assert.rejects(client.authorize(next), (error) => !error.message.includes("secret-provider-error"));
  assert.equal(opened, 1);
});

test("tokens are scoped to a provider within this worker and removed locally", async () => {
  const OAuth = createOAuth();
  const client = new OAuth.PKCEClient({ providerName: "Test" });
  await client.setTokens({ access_token: "fake", refresh_token: "test-only", expires_in: 0, scope: ["read", "write"] });
  const tokens = await new OAuth.PKCEClient({ providerName: "Test" }).getTokens();
  assert.equal(tokens.accessToken, "fake");
  assert.equal(tokens.refreshToken, "test-only");
  assert.equal(tokens.scope, "read write");
  assert.equal(tokens.isExpired(), true);
  assert.equal(await new OAuth.PKCEClient({ providerName: "Other" }).getTokens(), undefined);
  assert.equal(await new (createOAuth().PKCEClient)({ providerName: "Test" }).getTokens(), undefined);
  await client.removeTokens();
  assert.equal(await client.getTokens(), undefined);
});
