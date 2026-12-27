function openEntry(account) {
  const { Entry } = require("@napi-rs/keyring");
  return new Entry("Bloodcast Extensions", account, { linux: { store: "secret-service" } });
}

// Sign-ins of one extension, kept in the system keyring. Without a keyring they last for one run.
function tokenStore(account, connect = openEntry) {
  let entry;
  let saved = {};
  if (account) {
    try {
      entry = connect(account);
      const value = JSON.parse(entry.getPassword() ?? "{}");
      if (value && typeof value === "object" && !Array.isArray(value)) saved = value;
    } catch {}
  }
  const tokens = new Map(Object.entries(saved));
  function save() {
    try {
      if (tokens.size) entry?.setPassword(JSON.stringify(Object.fromEntries(tokens)));
      else entry?.deleteCredential();
    } catch {}
  }
  return {
    get: (id) => tokens.get(id),
    set(id, value) { tokens.set(id, value); save(); },
    delete(id) { if (tokens.delete(id)) save(); },
    entries: () => [...tokens],
  };
}

async function revoke({ revocationEndpoint, clientId, refreshToken, accessToken }) {
  if (!revocationEndpoint || !clientId) return;
  const url = new URL(revocationEndpoint);
  if (url.protocol !== "https:" || url.username || url.password || url.hash) return;
  await fetch(url, {
    method: "POST", redirect: "error", signal: AbortSignal.timeout(10_000),
    body: new URLSearchParams({
      token: refreshToken ?? accessToken, token_type_hint: refreshToken ? "refresh_token" : "access_token", client_id: clientId,
    }),
  });
}

module.exports = { revoke, tokenStore };
