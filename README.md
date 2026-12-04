# Huddle

<img src="docs/images/icon.png" width="96" align="right" alt="Huddle icon">

Huddle keeps **groups of apps together in your Mac's Dock and on your desktop**. Each group can have its own Dock icon and its own desktop folder. Hover the Dock icon to see the group's apps, click to open the group, and drop apps on it to add them.

**[Website](https://axialforge.github.io/huddle/)** · **[Download the latest version](https://github.com/AxialForge/huddle/releases/latest/download/Huddle.dmg)** · [Releases](https://github.com/AxialForge/huddle/releases) · [User manual](docs/UserManual.md)

![Groups window](docs/images/groups-window.png)

> **Signed and notarized by Apple.** Huddle is signed with a Developer ID and has passed Apple's notarization check, so it opens normally. (That isn't App Store review; see [why it's not on the App Store](#why-isnt-huddle-on-the-mac-app-store).)

## Features
- Named, coloured groups, with suggestions built from the apps you have installed.
- A Dock icon per group, drawn from its apps, matching the macOS icon style (Default, Dark, Clear, Tinted). Click opens the group, Option-click opens every app, dropping apps adds them.
- Hover shelf above the Dock icon, with badges and running dots.
- Drop panel while you drag an app toward the Dock; "Add to a group?" when you add an app to the Dock; a card beside the Dock's right-click menu.
- Desktop folders: click to open in place, drag to move, drop apps in. Each has its own name, colour, transparency, icon and size.
- Control-Option-1 to 9 show a group's shelf at the pointer.
- Launch All and Quit All.
- A six-screen tutorial, and one button that sets up every permission.

## Requirements
- macOS 14 Sonoma or later. Universal app for Apple silicon and Intel (Intel not tested yet).
- Optional: the **Accessibility** permission, for the features that watch the Dock (hover shelf, drop panel, right-click card, "Add to a group?"). Everything else works without it. See [Permissions & Privacy](docs/Permissions-and-Privacy.md).

## Why isn't Huddle on the Mac App Store?
Mac App Store apps must run in Apple's sandbox, which stops an app from changing the Dock's settings or watching the Dock through Accessibility. Those are exactly what Huddle's Dock features do. An App Store version could only offer groups and desktop folders, so Huddle is released here instead, free, with its source code public. [More detail](https://axialforge.github.io/huddle/#app-store).

## Privacy
Huddle makes no network connections and has no account, analytics or ads. Your groups are stored in `~/Library/Application Support/Huddle/groups.json`.

## Install
1. [Download Huddle.dmg](https://github.com/AxialForge/huddle/releases/latest/download/Huddle.dmg), open it, and drag **Huddle** to **Applications**.
2. Open Huddle, and click **Open** when macOS asks about an app downloaded from the internet.
3. Follow the tutorial, and click **Set Up All Permissions** on its last screen.

## Build it yourself
```bash
./build.sh      # makes build/Huddle.app
./package.sh    # makes build/Huddle.dmg
./release.sh    # makes build/release/ with the DMGs and checksums, and prints the publish command
```
Needs Xcode or the Xcode command line tools (Swift 5.9 or later).

## Documentation
| Document | For |
|---|---|
| [User Manual](docs/UserManual.md) | Everyday use, every setting |
| [Permissions & Privacy](docs/Permissions-and-Privacy.md) | What Huddle asks for and why |
| [Troubleshooting](docs/Troubleshooting.md) | Fixes for common problems |
| [Architecture](docs/Architecture.md) | How it works inside |
| [Building & Releasing](docs/Building-and-Releasing.md) | Build, sign, package, publish |
| [Testing Checklist](docs/Testing-Checklist.md) | Manual test pass before a release |
| [Changelog](CHANGELOG.md) | What changed |

## Licence
[MIT](LICENSE) © 2026 AxialForge
