# Bloodcast Raycast bridge

Bun 1.5+ sidecar for discovering and running trusted Raycast extensions. The launcher searches Raycast's online catalog and also ships a [bundled catalog](STORE.md) for offline use. There’s no web view or Raycast installation required.

```sh
# From the directory containing bridge/
bun install --cwd bridge --frozen-lockfile --ignore-scripts
(cd bridge && bun test)
bun bridge/bridge.cjs "$HOME/.bloodcast/extensions" "$HOME/.bloodcast/state"
```

The Mac app compiles the bridge ahead of time:

```sh
bun compile --trim --aot-allow-code-from-disk bridge/bridge.cjs --outfile Bridge
(cd bridge && BRIDGE="$PWD/../Bridge" bun test)
```

The compiled bridge has no JIT. It interprets extension code, and an extension that replaces built-in methods such as `Array.prototype.push` fails there. Adding missing methods works.

Use a separate, private state directory. The two paths are arguments, not hardcoded defaults.

## Prepare extensions offline from the launcher

Each immediate subdirectory of the extensions root should be a real directory containing one extension, for example:

```text
extensions/
  base64/
    package.json
    assets/command-icon.png
    src/index.tsx
    src/encode.tsx
    src/util/index.ts
    node_modules/
```

`package.json` must declare `commands` with `name`, `title` and `mode` (`view` or `no-view`). Entries are resolved as `src/<name>` or `src/<name>/index` with a `.tsx`, `.ts`, `.jsx` or `.js` suffix. Malformed manifests, missing entries, hidden folders, symlinked extension directories and other modes are skipped.

Review the source, manifest, lockfile and dependency tree. If the extension uses packages other than React and `@raycast/api`, prepare them **before launching**, e.g. `npm ci --omit=dev --ignore-scripts` in the reviewed extension folder when it has an npm lockfile. `@raycast/utils` is an extension dependency, not a bridge shim.

## Online Store

`market` requests use Raycast’s `store_listings` and `store_listings/search` endpoints. They return a sequence-tagged `market` snapshot followed by `artwork` updates. Search text is sent to Raycast, not stored on disk. The cache contains public images, not release URLs. Canceled searches cannot replace newer results.

Only `remote-install`, after a native confirmation, downloads a release. It must match the selected public listing and publisher. The bridge only fetches archives from `extensions.raycast-releases.com`, checks archive paths, size and structure, and installs without executing package scripts. Limits are 24 MiB downloaded, 64 MiB unpacked, 16 MiB per file and 2,048 entries. A `.bloodcast-release` receipt distinguishes these root-level JS commands from local source folders. The receipt detects changes; it is not a publisher signature. Uninstall refuses altered copies.

**Trust boundary:** `list` inspects manifests and file metadata; only `run` starts a command. The bridge bundles it in memory with Bun and runs it in a disposable child process with the extension folder as its working directory. This separates lifecycle and console output, **not permissions**. Code and dependencies have the user's filesystem, clipboard, process, environment and network access. They can perform side effects, start other processes, or transmit data. Do not point this at unreviewed extensions. The host discards ordinary child stdout/stderr and returns generic runtime errors. Extension-defined rows, details and notifications are intentionally sent to the caller; don't log the protocol.

## Configuration and state

Provide `<state-dir>/<folder>/preferences.json` as a JSON object. The desktop app uses `~/.bloodcast/storage` as the state directory by default. Declared settings use manifest defaults, then top-level settings, then optional `$commands` overrides:

```json
{
  "defaultAction": "copy",
  "upperCaseLetters": false,
  "$commands": {
    "generate": { "upperCaseLetters": true }
  }
}
```

Required preferences and arguments must be set before launch. `Configure Extension` opens an editor for supported command and extension preferences without evaluating the extension. Password entry is deliberately unavailable. `getPreferenceValues()` reads the resolved settings, including at module initialization. `environment.supportPath`, `storage.json` (LocalStorage) and `cache.json` (Cache) use this same per-folder directory. Extension state is local **plaintext**; protect it and keep it out of version control. Use one host per state directory. Cache subscriptions work within a command, without LRU eviction.

## NDJSON

Write one JSON object per line on stdin. Read stdout continuously, not as a fixed one-reply-per-request RPC. A view may publish additional snapshots when hooks, async calls or timers update. Each view snapshot replaces the previous one; omitted fields default to empty/false. Keep stdin open while interacting.

```jsonl
{"op":"list"}
{"op":"run","id":"http-status-codes/index","args":{}}
{"op":"search","text":"not found"}
{"op":"action","index":0,"action":1}
{"op":"run","id":"uuid-generator/generate","args":{"numberOfUUIDsToGenerate":"2"}}
{"op":"back"}
{"op":"close"}
```

Wait for the updated rows before acting. `list` returns `items` with `id` (`folder/command`), `title`, `subtitle` (extension title), `icon` (absolute local file or empty) and `mode`. View rows use `id`, `title`, `subtitle`, `icon` and `actions` (ordered titles). For example:

```json
{"items":[{"id":"27","title":"404","subtitle":"Not Found","icon":"","actions":["Open in Browser","Copy Code"]}],"placeholder":"Filter by code or description","detail":"","message":"","done":false}
```

`index` and `action` are zero-based positions in the most recent snapshot. `back` pops a pushed view, or finishes the root. `close` and a new `run` cancel the previous worker; `done:true` ends a command, not the host. `no-view` commands return their last HUD/toast in `message`. An `error` is safe to display; an action error can leave the current view usable.

## Compatibility

- Real React hooks and effects via a custom reconciler. `List` supports sections, empty views, keyword/title/subtitle filtering, `onSearchTextChange`, custom actions and flattened action groups. `Detail` sends Markdown and simple metadata as text, plus an actions row if needed. List item details become a trailing **Show Details** action. `Action.Push` and `useNavigation` preserve the previous screen when navigating back.
- Text clipboard, file/URL opening and Finder reveal use argument arrays and stdin, not a shell. Paste is forwarded to the native launcher. Rich clipboard history and OCR are launcher commands, not extension APIs.
- Grids use native tiles with local images. Forms use selectable rows, text entry and pickers; file paths and dates use text input. Remote images, secure fields, some selection events, pagination, menu bar commands, AI APIs, scheduling and compiled extensions are unsupported. `confirmAlert` declines rather than auto-approving.
- OAuth PKCE requires a provider that accepts a dynamic loopback redirect (`http://127.0.0.1:<port>/oauth/callback`). Extensions exchange the authorization code. Tokens are scoped to the current command worker, not stored persistently. Browser sign-in needs an interactive desktop.

## Checks with public extensions

`bun test` uses disposable local fixtures, not external services. `test/upstream.cjs` is a separate opt-in Linux smoke test. It was exercised against reviewed files from [raycast/extensions at 5a645249](https://github.com/raycast/extensions/tree/5a64524918e1af26a582bb33d608cf535dd84329/extensions): `http-status-codes/index` search and copy, `base64/encode` and `base64/index` live conversion, `uuid-generator/generate` and `uuid-generator/viewHistory` persistence and copy.

To reproduce, prepare those three extension folders at that revision with their lockfile dependencies as above. Run from `bridge/` with `xclip`, `xauth` and Xvfb installed. Use the isolated display; this test intentionally changes its clipboard.

```sh
BRIDGE_UPSTREAM=/absolute/path/to/extensions xvfb-run -a bun test ./test/upstream.cjs
```
