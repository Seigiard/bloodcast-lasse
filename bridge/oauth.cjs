const http = require("node:http");
const { createHash, randomBytes } = require("node:crypto");
const { once } = require("node:events");

const RedirectMethod = {
  Web: "web", App: "app", AppURI: "appURI", Loopback: "loopback",
  ClientIdMetadataDocument: "clientIdMetadataDocument",
};
const timeout = 120_000;
const random = () => randomBytes(32).toString("base64url");
const invalid = () => new Error("OAuth requires an HTTPS provider and a PKCE loopback redirect.");

function providerURL(endpoint) {
  let url;
  try { url = new URL(endpoint); } catch { throw invalid(); }
  if (url.protocol !== "https:" || url.username || url.password || url.hash ||
      url.searchParams.has("client_secret") || url.searchParams.has("code_verifier")) throw invalid();
  return url;
}

async function createRequest({ endpoint, clientId, scope, extraParameters = {} }) {
  if (!clientId) throw invalid();
  const url = providerURL(endpoint);
  for (const [key, value] of Object.entries(extraParameters)) {
    if (key === "client_secret" || key === "code_verifier") throw invalid();
    url.searchParams.set(key, value);
  }
  const state = random();
  const codeVerifier = random();
  const codeChallenge = createHash("sha256").update(codeVerifier).digest("base64url");
  const server = http.createServer();
  server.listen(0, "127.0.0.1");
  await once(server, "listening");
  server.unref();
  const host = `127.0.0.1:${server.address().port}`;
  const redirectURI = `http://${host}/oauth/callback`;
  const required = {
    response_type: "code", client_id: clientId, redirect_uri: redirectURI,
    code_challenge: codeChallenge, code_challenge_method: "S256", state,
  };
  for (const [key, value] of Object.entries(required)) url.searchParams.set(key, value);
  if (scope) url.searchParams.set("scope", scope);
  const request = { clientId, codeVerifier, codeChallenge, state, redirectURI, toURL: () => url.href };
  let active;
  const timer = setTimeout(close, timeout).unref();
  function close() {
    clearTimeout(timer);
    server.close();
    active?.reject(new Error("Authorization cancelled or expired."));
    active = undefined;
  }
  server.on("request", (req, res) => {
    res.setHeader("Cache-Control", "no-store");
    res.setHeader("Referrer-Policy", "no-referrer");
    res.setHeader("Content-Security-Policy", "default-src 'none'");
    res.setHeader("Content-Type", "text/plain; charset=utf-8");
    res.setHeader("Connection", "close");
    const [path, query] = req.url.split("?", 2);
    const params = new URLSearchParams(query);
    const valid = active && req.method === "GET" && req.headers.host === host && path === "/oauth/callback" &&
      params.getAll("state").length === 1 && params.get("state") === state;
    const denied = params.has("error");
    if (!valid || (!denied && (params.getAll("code").length !== 1 || !params.get("code")))) {
      res.writeHead(400).end("Invalid authorization response.");
      return;
    }
    res.end(denied ? "Authorization declined." : "Authorization complete. You can close this tab.");
    const { resolve, reject } = active;
    active = undefined;
    close();
    if (denied) reject(new Error("Authorization declined."));
    else resolve({ authorizationCode: params.get("code") });
  });
  async function authorize(input, open) {
    try {
      const target = providerURL(input === request ? request.toURL() : input?.url);
      if (!server.listening || url.origin !== target.origin || url.pathname !== target.pathname) throw invalid();
      for (const [key, value] of Object.entries(required)) {
        if (target.searchParams.getAll(key).length !== 1 || target.searchParams.get(key) !== value) throw invalid();
      }
      const result = new Promise((resolve, reject) => { active = { resolve, reject }; });
      const browser = Promise.resolve().then(() => open(target.href)).catch(() => {
        throw new Error("Could not open the authorization page.");
      });
      const [response] = await Promise.all([result, browser]);
      return response;
    } finally {
      close();
    }
  }
  return { request, authorize, close };
}

module.exports = function createOAuth(open, onAuth = () => {}) {
  const tokens = new Map();
  class PKCEClient {
    #pending;
    constructor({ providerName, providerId = providerName, providerIcon, description, redirectMethod }) {
      Object.assign(this, { providerName, providerId, providerIcon, description, redirectMethod });
    }
    async authorizationRequest(options) {
      this.#pending?.close();
      this.#pending = await createRequest(options);
      return this.#pending.request;
    }
    async authorize(input) {
      const pending = this.#pending;
      this.#pending = undefined;
      if (!pending) throw invalid();
      onAuth(true);
      try {
        return await pending.authorize(input, open);
      } finally {
        onAuth(false);
      }
    }
    async setTokens(options) {
      const accessToken = options.accessToken ?? options.access_token;
      if (typeof accessToken !== "string" || !accessToken) throw new Error("Missing access token.");
      tokens.set(this.providerId, {
        accessToken,
        refreshToken: options.refreshToken ?? options.refresh_token,
        idToken: options.idToken ?? options.id_token,
        expiresIn: options.expiresIn ?? options.expires_in,
        scope: Array.isArray(options.scope) ? options.scope.join(" ") : options.scope,
        updatedAt: Date.now(),
      });
    }
    async getTokens() {
      const token = tokens.get(this.providerId);
      if (!token) return;
      return {
        ...token, updatedAt: new Date(token.updatedAt),
        isExpired: () => token.expiresIn != null && Date.now() >= token.updatedAt + Number(token.expiresIn) * 1000,
      };
    }
    async removeTokens() { tokens.delete(this.providerId); }
  }
  return { PKCEClient, RedirectMethod };
};
