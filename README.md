# Bloodcast

A keyboard launcher built in Blood. The search engine, command state, calculator, preferences and extension protocol live in `.blood` files. AppKit, GTK 3 and Win32 draw the controls. Blood indexes local manifests without running JavaScript. The Node helper starts on demand for extensions, the Store, AI, OCR, currency updates and encrypted history. It stops after 20 seconds without active tasks.

Press Option–Space on macOS or Alt–Space elsewhere. If that shortcut is taken, Bloodcast tries Ctrl–Alt–Space. On desktops that reserve both, including most Wayland setups, bind the executable in the desktop’s shortcut settings. It runs once per invocation there.

Type an app name or a calculation like `128 * 1.25`. Use ↑/↓ and Return, Tab to switch categories and ⌘K for Actions. Use Ctrl instead of ⌘ on Linux and Windows. Escape clears the query, goes back, then hides the panel. Search for “Quit Bloodcast” to stop the process.

Press ⌘, (Ctrl+, on Linux and Windows) or run “Bloodcast Settings” to open the native settings window. Changes save immediately. Close it to return to the launcher.

The first-run window shows your actual shortcut and lets you choose a theme and whether to keep clipboard history. Run **Welcome to Bloodcast** to reopen it. Favorites, note pins and settings live in `~/.bloodcast/settings.json`.

## Everyday shortcuts

- Select an app or command and press ⌘K → Set Alias or Set Hotkey. Type `gh` or `Ctrl+Alt+G` and press Return. Use letters or digits with modifiers. Submit an empty value to remove a shortcut. **Manage Hotkeys and Aliases** lists the available commands. Usage counts and recent launches help rank matches locally. Search queries aren’t saved.
- **Window Management** targets the previous app. Snap to halves, thirds and quarters, center, maximize, restore, or move to another display. macOS requires Accessibility access for the app. Linux needs an EWMH-compatible X11 desktop; global shortcuts and moving other apps are unavailable on Wayland.
- **Switch Windows** searches open windows by title and app. **Switch Applications** groups windows by app. Press Return to focus a result or ⌘K to refresh. macOS can switch apps without Accessibility access; grant it for individual windows. On Linux this requires X11 with an EWMH window manager.
- **Search Files** starts at home. Start typing to filter the current folder; two characters also search subfolders in the background. ⌘P switches between files and folders. Return opens a file or enters a folder. Escape clears the query, then returns to the previous search. Use ⌘K to reveal an item or copy its name or path.
- **Create Snippet** and **Create Quicklink** use a `Name:` line, an optional `Keyword:` line and the template below. Enter a keyword in the launcher and press Return, or assign a global shortcut. This is explicit expansion, not background monitoring of your keystrokes. Try `Hi {argument}, today is {date}.` or `https://github.com/search?q={query}`. `{time}` and `{clipboard}` also work in snippets. Quicklinks encode substitutions and reject clipboard access. Templates are plaintext; don’t put secrets in them.
- Try `32 F to C`, `1 GiB in MB`, `2,5 km in miles` or `100 USD in DKK`. Currency results show the date of the [ECB reference rates](https://www.ecb.europa.eu/stats/eurofxref/eurofxref-daily.xml), not live trading prices. Run **Refresh Exchange Rates** to replace the local snapshot. Return copies the number.

File search uses Spotlight at the root of your home folder on macOS. Elsewhere, a short-lived Blood process scans names, not contents. Hidden directories, symlinks and common dependency and cache trees are excluded from recursive scans. Results are bounded to 200 immediate entries and up to 100 recursive matches. A broad search can be partial. No filename index is written to disk.

## Notes and clipboard

Use **Create Note** (⌘N) or **Create Daily Note**. The first line becomes the title. Save with ⌘S. Notes are plain Markdown files under `~/.bloodcast/notes`, not synced or encrypted. **Search Notes** searches titles and text. ⌘. pins a note; ⌘K shows copy, duplicate, reveal and delete actions.

**Clipboard History** starts off. If enabled, it retains up to 50 recent items and 50 pins in memory. This can include sensitive data. Text is limited to 32 KiB. Images and file references (not file contents) are limited to 4 MiB per item and share a bounded media cache. Use ⌘P to filter, ⌘. to pin, ⌘Return to copy text and ⌘K → Recognize Text for local OCR. Direct text paste needs macOS event access, Windows focus or X11 with `xdotool`. Some apps reject synthetic input.

**Encrypted Clipboard History** is a separate opt-in command. It encrypts the archive with a key held in the OS credential store. Turning off clipboard history clears entries and requests removal of the saved archive and key. Linux requires a running Secret Service. A locked or missing keyring never causes a plaintext fallback. See [clipboard storage](bridge/CLIPBOARD.md).

## Ask AI

Type a question, choose a provider and press Return. The macOS bundle uses Apple’s on-device Foundation Models on supported Macs with Apple Intelligence enabled. Alternatively run Ollama on `127.0.0.1:11434` with a local `llama3.2` model, or set `BLOODCAST_OLLAMA_MODEL` before launch. No model is downloaded automatically.

OpenAI and Anthropic require `BLOODCAST_OPENAI_KEY` or `BLOODCAST_ANTHROPIC_KEY` in the app’s environment. Override the model with `BLOODCAST_OPENAI_MODEL` or `BLOODCAST_ANTHROPIC_MODEL`. A native dialog asks before sending a cloud question. Local requests never fall back to cloud. Answers can be copied or saved as notes.

## Project layout

Start at [src/main.blood](src/main.blood). The Blood files share one `bloodcast` namespace. The native adapters display the current view and send input back to Blood.

| Folder | Responsibility |
| --- | --- |
| [src/app](src/app) | State, event loop, navigation, actions, rendering and native interface |
| [src/search](src/search) | Command catalog, ranking, application discovery and file search |
| [src/features](src/features) | Clipboard, notes, shortcuts, calculator, conversions, AI and window tools |
| [src/extensions](src/extensions) | Extension discovery, commands, host protocol and Store state |
| [native](native) | [AppKit](native/macos), [GTK](native/linux) and [Win32](native/windows) adapters |
| [bridge](bridge) | Node host, extension workers, Raycast views and package installation |
| [tests](tests) and [bridge/test](bridge/test) | Blood and Node tests, respectively |
| [icons](icons) and [examples](examples) | Bundled assets and a sample extension |

For example, a Store query goes from [events.blood](src/app/events.blood) through [store.blood](src/extensions/store.blood) to [marketplace.cjs](bridge/marketplace.cjs). [view.blood](src/app/view.blood) decides whether to show results, loading placeholders or an empty state.

## Build

Install [Blood 0.0.22](https://github.com/anomalyco/blood/releases/tag/v0.0.22). Use Node 22+ and npm for extensions. Run commands from this folder.

### Apple silicon Mac

Use the Xcode 26 or newer command line tools. On macOS 26+, the launcher and floating menus use `NSGlassEffectView` and the dropdowns use AppKit glass buttons. Older systems use vibrancy and standard menus. Reduce Transparency or turning off translucency gives the launcher an opaque surface. Reduce Motion disables custom transitions and the loading pulse. A small Swift helper calls Apple Intelligence and Vision.

```sh
./mac-app
open dist/Bloodcast.app
```

This makes a locally signed build, not a notarized distribution. It records the local Node executable path inside the bundle. Rebuild if you move or upgrade Node. Quit the running copy before replacing it.

### Linux

On Ubuntu, install `clang pkg-config libgtk-3-dev libx11-dev libglib2.0-bin`. Extension clipboard commands use `xclip` or `wl-clipboard`. OCR uses `tesseract-ocr`. The GTK panel is opaque. Wayland placement is compositor-controlled.

```sh
export BLOOD_CC="$PWD/linux-cc"
blood build
npm ci --prefix bridge --ignore-scripts --no-bin-links
./bloodcast
```

### Windows x64

Use the Blood Windows toolchain with Clang, MSVC build tools and a recent Windows SDK. In a developer shell:

```powershell
blood build
npm ci --prefix bridge --ignore-scripts --no-bin-links
.\bloodcast.exe
```

Install Tesseract on `PATH` for OCR. The Win32 adapter was cross-compiled and exercised in Wine, not tested on Windows hardware.

## Extensions

Open **Store** to search the live Raycast catalog. Try “Spotify” or “GitHub”. Press Return for details and again to install. Confirm the native prompt, then run a command from that page or root search. Use ⌘K for the original listing, source and uninstall. Bloodcast only removes unmodified copies it installed and keeps their preferences and local storage.

The Store sends its search text to Raycast after a short typing pause. It loads public listing metadata and caches icons and author avatars. Only an explicit install downloads a release. This is not a compatibility guarantee: some extensions need Raycast-only APIs or platform services. Live search depends on Raycast's public web endpoints, which may change.

Press ⌘P to filter results. **Installed** and **Bundled** use local data. If Raycast is unavailable, the Store falls back to installed releases and 20 [bundled adaptations](bridge/STORE.md) with 25 commands.

To try another extension, search for **Manage Extensions → Open Extensions Folder**. Copy a trusted Raycast source folder directly inside it, then run **Reload Extensions**. For a local example, copy `examples/symbols` and search for “Search Symbols”. No Raycast installation is required.

Each extension needs a `package.json` with `commands` and matching `src` entry points. Install any extra dependencies yourself after reviewing them. Commands run as your user, **not in a sandbox**. Preferences and local storage are plaintext in `~/.bloodcast/storage/<folder>/`. Set `BLOODCAST_HOME` to isolate test data.

The bridge supports text arguments, no-view commands, searchable lists, grids, form editing, actions, plain-text details, React hooks, clipboard operations, local storage and loopback OAuth PKCE. Select an extension command and use ⌘K → Configure Extension to edit supported preferences. This isn’t full Raycast API parity. See [the bridge notes](bridge/README.md) for limits and upstream smoke tests.

## Check

```sh
blood test && blood check && blood lint bloodcast && blood build
npm test --prefix bridge
```

On Linux use the `BLOOD_CC` setting above. On macOS install the test dependencies with `npm ci --prefix bridge --ignore-scripts --no-bin-links` if you have only built the app bundle.

The bundled interface glyphs are from Lunicons. Keep them with the application.
