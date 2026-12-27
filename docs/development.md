# Building Bloodcast

You need [Blood 0.0.24](https://github.com/anomalyco/blood/releases/tag/v0.0.24). Extensions run on [Bun](https://bun.com) 1.5 or newer, and the Mac app needs it to build. Run everything from the repository root.

If you have [just](https://just.systems), run `just` to see shortcuts for everything below, such as `just ci`, `just run` and `just upgrade 0.0.25`.

## macOS

You need an Apple silicon Mac with the Xcode 27 command line tools or newer.

```sh
./mac-app
open dist/Bloodcast.app
```

To install it, quit the running copy first:

```sh
ditto dist/Bloodcast.app /Applications/Bloodcast.app
```

This build is signed locally, not notarized, and doesn't update itself.

It runs on macOS 15 and newer. Liquid Glass needs macOS 26, and older versions get vibrancy and standard menus. Reduce Motion and Reduce Transparency are respected.

## Linux

On Ubuntu:

```sh
sudo apt install clang pkg-config libgtk-3-dev libx11-dev libglib2.0-bin
export BLOOD_CC="$PWD/linux-cc"
blood build
bun install --cwd bridge --frozen-lockfile --ignore-scripts
./bloodcast
```

Extensions that use the clipboard need `xclip` or `wl-clipboard`. Reading text from images needs `tesseract-ocr`.

## Windows

You need Clang, the MSVC build tools and a recent Windows SDK. In a developer shell:

```powershell
blood build
bun install --cwd bridge --frozen-lockfile --ignore-scripts
.\bloodcast.exe
```

Reading text from images needs Tesseract on `PATH`. This has only been tested in Wine, not on a real Windows machine.

## Tests

```sh
blood check && blood test && blood lint bloodcast
bun install --cwd bridge --frozen-lockfile --ignore-scripts
(cd bridge && bun test)
```

On Linux, set `BLOOD_CC` as above first.

## Releasing

Publish a GitHub release tagged like `v0.1.0`. The [release workflow](../.github/workflows/release.yml) builds the Mac app, signs and notarizes it, and attaches the downloads and the update feed. The release stays a pre-release until that's done. If it fails, or GitHub has no Mac free, re-run the job.

Run the workflow by hand to test signing without publishing anything.

`bun compile` turns the bridge into one machine-code program, so nobody needs Bun installed on a Mac. The release attaches it as its own download, and [bridge/runtime.sh](../bridge/runtime.sh) fetches it the first time something needs it and checks its hash. The Bun version is pinned in the workflow.

It needs the `APPLE_TEAM_ID` variable and these secrets:

| Secret | What it is |
| --- | --- |
| `APPLE_CERTIFICATE_P12_BASE64` | Developer ID certificate and private key |
| `APPLE_CERTIFICATE_PASSWORD` | Password for that file |
| `APPLE_NOTARY_KEY_P8_BASE64`, `APPLE_NOTARY_KEY_ID`, `APPLE_NOTARY_ISSUER_ID` | App Store Connect team key |
| `SPARKLE_ED_PRIVATE_KEY` | Signs updates, and has to match `SUPublicEDKey` in [Info.plist](../native/macos/Info.plist) |

Keep a backup of the Sparkle key. Without it, installed copies can't update.

## Finding your way around

Start at [src/main.blood](../src/main.blood).

| Folder | What's in it |
| --- | --- |
| [src/app](../src/app) | State, events, navigation and what gets drawn |
| [src/search](../src/search) | Ranking, apps and files |
| [src/features](../src/features) | Clipboard, notes, snippets, math, AI and windows |
| [src/extensions](../src/extensions) | Extensions and the Store |
| [native](../native) | AppKit, GTK and Win32 |
| [bridge](../bridge) | Runs extensions on Bun, with its own tests |
| [scripts/macos](../scripts/macos) | Signing, notarizing and packaging |

Blood keeps all the state. The native code draws it and sends input back. The bridge only starts when something needs it, like an extension, the Store, Ollama, cloud AI or encrypted history, and stops after 20 idle seconds.
