# Roadmap

## Done in 1.1 (released 4 December 2026)
- [x] Battery use in Settings, with Save power on battery
- [x] Desktop folders, stage 1 (show, open in place, drag, drop, remembered position)
- [x] Desktop folders, stage 2 (appearance): name, colour, transparency, icon and size, desktop only. Clicking a folder opens it in place, as a panel of apps on the desktop.
- [x] Tutorial: on first launch, and a "Show Tutorial" button in Settings
- [x] Final polish pass so the app is release-ready
- [x] One real Option-click on a Dock tile (launch-all) to confirm
- [x] Fix: Dock labels reset to "Huddle-XXXXXXXX" are repaired at launch
- [x] Fix: unused desktop-folder pictures are deleted
- [x] Universal app (Apple silicon and Intel)

## Published
- [x] Repository prepared: `git init`, `.gitignore`, MIT licence, `release.sh`
- [x] Checked files and screenshots for personal details; copyright is "AxialForge"; commits use GitHub's no-reply address
- [x] App ID changed from `local.huddle.app` to `io.github.axialforge.huddle`, with settings copied across
- [x] Website on GitHub Pages: https://axialforge.github.io/huddle/ (how it works, permissions, why it's not on the App Store, install, releases)
- [x] Apple Developer ID signing and notarization, built into `build.sh` and `package.sh`
- [x] Published on GitHub: https://github.com/AxialForge/huddle, with the signed and notarized `Huddle.dmg` in Releases
- [x] Settings → About links to the website, releases, source code and issue tracker

## Next
- [ ] Set Up All Permissions on a Mac where Accessibility isn't allowed yet
- [ ] Second display: unplug and replug with a folder on it
- [ ] Test on an Intel Mac
- [ ] Build Dock icons off the main thread, so Huddle never pauses while one is made
- [ ] Automatic updates (Sparkle), so people don't have to download new versions by hand
