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

Extensions run as you, not in a sandbox, so only install ones you trust.

| What works | Mac | Linux and Windows |
| --- | --- | --- |
| Lists, grids and detail pages | Native, with sections, tags, markdown and images | Simple rows, tiles and text |
| Forms | Native controls | One field at a time |
| Actions and filters | Yes, with the extension's own shortcuts | Yes, without its shortcuts |
| Toasts and confirmations | Yes | Yes |
| Settings, storage, copying text and files | Yes | Yes |
| Password fields | Yes, saved in your Keychain | Yes, saved in your keyring |
| Menu bar commands | Yes | No, same as Raycast on Windows |
| Background refresh and opening other commands | Yes | Yes |
| Raycast AI | Yes, through your Ask AI provider | Yes, through your Ask AI provider |
| Reading selected text | Yes, with Accessibility access | Linux only |
| Signing in, like Linear and GitHub | Brand new and barely tested | Mostly not yet |

Not yet: AI chat tools, and extensions that need Swift or Rust helpers.

The [bridge notes](bridge/README.md) have the details.

## The code

- `src/` is the app itself, all Blood
- `native/` draws the windows on each platform
- `bridge/` runs Raycast extensions on Bun
- `tests/` has the Blood tests

Icons are from [Lunicons](https://lunicons.app).
