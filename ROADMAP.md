# Roadmap

## Next
- [x] Battery use in Settings, with Save power on battery
- [x] Desktop folders, stage 1 (show, open in place, drag, drop, remembered position)
- [x] Desktop folders, stage 2 (appearance): groups shown as folders on the desktop, with name, colour, transparency and a custom icon (desktop only). Decided: clicking a folder opens it in place, as a panel of apps on the desktop. Mockup: https://claude.ai/artifact/VSjwyDhXcWqSAZW8b3RyWz
- [x] Tutorial: on first launch, and a "Show Tutorial" button in Settings
- [x] Final polish pass so the app is release-ready
- [x] One real Option-click on a Dock tile (launch-all) to confirm
- [ ] Set Up All Permissions on a Mac where Accessibility isn't allowed yet
- [ ] Second display: unplug and replug with a folder on it
- [ ] Build Dock icons off the main thread, so Huddle never pauses while one is made

## Publishing (later)
- [ ] Prepare the repository locally: `git init`, `.gitignore` (exclude `build/`), licence, release script
- [ ] Check screenshots and files for personal details (desktop folders, Safari tabs, certificate name, copyright line)
- [ ] Change the app ID from `local.huddle.app` to a real one
- [ ] Publish on GitHub: source code, plus `Huddle.dmg` in Releases
- [ ] Optional: Apple Developer ID ($99 a year) and notarization, so there's no security warning
- [ ] Optional: Sparkle automatic updates, and point the About button at the download page
