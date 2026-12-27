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

// Password preferences. Saving fails loudly, because there is no plain text fallback.
function secretStore(account, connect = openEntry) {
  let known = account ? undefined : {};
  const entry = () => connect(`${account}:preferences`);
  return {
    load() {
      if (known) return known;
      try {
        const value = JSON.parse(entry().getPassword() ?? "{}");
        known = value && typeof value === "object" && !Array.isArray(value) ? value : {};
      } catch {
        known = {};
      }
      return known;
    },
    save(values) {
      try {
        if (!account) {}
        else if (Object.keys(values).length) entry().setPassword(JSON.stringify(values));
        else entry().deleteCredential();
      } catch {
        throw new Error("Couldn’t save to the system keyring. Unlock it and try again.");
      }
      known = values;
    },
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

module.exports = { revoke, secretStore, tokenStore };
