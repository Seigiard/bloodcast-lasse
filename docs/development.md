# Building Bloodcast

You need [Blood 0.0.22](https://github.com/anomalyco/blood/releases/tag/v0.0.22). Extensions also need Node 22+ and npm. Run everything from the repository root.

## macOS

You need an Apple silicon Mac with the Xcode 26 command line tools or newer.

```sh
./mac-app
open dist/Bloodcast.app
```

To install it, quit the running copy first:

```sh
ditto dist/Bloodcast.app /Applications/Bloodcast.app
```

The build is signed locally, not notarized. It remembers where Node is, so build again if you move or upgrade Node.

It runs on macOS 15 and newer. Liquid Glass needs macOS 26, and older versions get vibrancy and standard menus. Reduce Motion and Reduce Transparency are respected.

## Linux

On Ubuntu:

```sh
sudo apt install clang pkg-config libgtk-3-dev libx11-dev libglib2.0-bin
export BLOOD_CC="$PWD/linux-cc"
blood build
npm ci --prefix bridge --ignore-scripts --no-bin-links
./bloodcast
```

Extensions that use the clipboard need `xclip` or `wl-clipboard`. Reading text from images needs `tesseract-ocr`.

## Windows

You need Clang, the MSVC build tools and a recent Windows SDK. In a developer shell:

```powershell
blood build
npm ci --prefix bridge --ignore-scripts --no-bin-links
.\bloodcast.exe
```

Reading text from images needs Tesseract on `PATH`. This has only been tested in Wine, not on a real Windows machine.

## Tests

```sh
blood check && blood test && blood lint bloodcast
npm ci --prefix bridge --ignore-scripts --no-bin-links
npm test --prefix bridge
```

On Linux, set `BLOOD_CC` as above first.

## Finding your way around

Start at [src/main.blood](../src/main.blood).

| Folder | What's in it |
| --- | --- |
| [src/app](../src/app) | State, events, navigation and what gets drawn |
| [src/search](../src/search) | Ranking, apps and files |
| [src/features](../src/features) | Clipboard, notes, snippets, math, AI and windows |
| [src/extensions](../src/extensions) | Extensions and the Store |
| [native](../native) | AppKit, GTK and Win32 |
| [bridge](../bridge) | The Node side, with its own tests |

Blood keeps all the state. The native code draws it and sends input back. Node only starts when something needs it, like an extension, the Store, AI or encrypted history, and stops after 20 idle seconds.
