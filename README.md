<img src="icons/bloodcast.png" width="96" alt="">

# Bloodcast

I wanted something like Raycast that isn't tied to one OS, so I'm building it in [Blood](https://github.com/anomalyco/blood).

It opens apps, finds files, does math, keeps notes and clipboard history, and runs real Raycast extensions. The launcher is native everywhere: AppKit with Liquid Glass on macOS, GTK on Linux and Win32 on Windows.

![Browsing the Raycast Store in Bloodcast on macOS](docs/store.png)

> It's early. I use an Apple silicon Mac, Linux works, and Windows has only been tested in Wine. Not every Raycast extension runs yet.

## Get it

On an Apple silicon Mac, download the DMG from [Releases](https://github.com/lassejlv/bloodcast/releases/latest) and drag Bloodcast to Applications. It's signed, notarized and updates itself.

On Linux and Windows you need to [build it yourself](docs/development.md) for now.

## Use it

Press `⌥ Space` and type. It's `Alt Space` on Linux and Windows.

Try an app name, `what is $12 to dkk`, `time in tokyo`, `emoji` or `store`. `⌘K` shows what you can do with the selected result, and `Esc` takes you back.

The [guide](docs/guide.md) covers the rest: files, windows, emoji, system commands, snippets, notes, clipboard history and AI.

## Extensions

Open **Store** and search. Return shows the details, and Return again installs it.

Extensions run as you, not in a sandbox, so only install ones you trust. The [bridge notes](bridge/README.md) list what's supported.

## The code

- `src/` is the app itself, all Blood
- `native/` draws the windows on each platform
- `bridge/` is the Node process that runs Raycast extensions
- `tests/` has the Blood tests

Icons are from [Lunicons](https://lunicons.app).
