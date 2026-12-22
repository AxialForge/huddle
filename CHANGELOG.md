# Changelog

## 1.1.1 (December 2026)
- Build details that the app does not need are no longer in the download.
- Settings → About: Visit Website, plus links to Releases and updates, Source code on GitHub and Report a problem (replaces the unused View in App Store button).

## 1.1 (December 2026), first public release
- Desktop folders: show any group on the desktop. Click to open it in place, drag to move (its position is remembered), drop apps to add them, right-click for more.
- Folder appearance: name, colour (presets or custom), transparency, icon (apps, folder, symbol, first app or your own image) and size, with a live preview. Right-click a folder for Rename… and Appearance….
- Tutorial: six screens on first launch, replayable from Settings → Help or the menu bar.
- Settings window is resizable and scrolls, so it fits smaller screens.
- Battery section in Settings with Huddle's measured energy use, and Save power on battery.
- Huddle menu has Settings… (⌘,) and Show Tutorial….
- The Appearance… button in the Groups window is full size and sits on the second row of the header.
- Safety: Huddle no longer writes the Dock if it can't read it first, so a failed read can't empty your Dock.
- Safety: if groups.json can't be read, a copy is kept as groups-unreadable-<date>.json before anything new is saved.
- Fix: turning Show on Desktop off and on again forgot the folder's position and look. It now just hides the folder.
- Fix: edits could land on the wrong group if the selection changed while a field was being edited.
- Fix: removing a folder image or resetting a folder left the copied image behind. Unused copies are now deleted.
- Fix: if the Dock replaced a group tile's label with its file name ("Huddle-XXXXXXXX"), it stayed that way. Huddle now puts the name back at launch.
- Runs natively on Apple silicon and Intel Macs (universal app). Intel is not yet tested.
- New app ID `io.github.axialforge.huddle` (was `local.huddle.app`). Settings are copied across on first launch; Accessibility has to be switched on again once.

## 1.0 (December 2026), not published
- Permanent **Add to Dock** / **In Dock** button in each group.
- Dock tiles follow the macOS icon style (Default, Dark, Clear, Tinted). The Dock now really refreshes to show redrawn icons: once right after a style change, and otherwise once when you leave Huddle.
- Finder windows Huddle opens are closed when you come back to Huddle.
- New app icon.
- Settings: Permissions section with **Set Up All Permissions**, About section with **View in App Store** and the data folder.
- Suggested groups from installed apps.
- App picker sheet with search.
- Fixes: renaming a group a second time didn't update its Dock label; the drop panel's "Create Group" label was cut off; Dock labels showed "Huddle-XXXXXXXX"; duplicate "New Group" labels; the picker sheet was taller than the window.

## Stage 4
Settings, ⌃⌥1–9 shortcuts, Locate…, DMG packaging, right-click card.

## Stage 3
Hover shelf, drop panel, "Add to a group?" prompt.

## Stage 2
Per-group Dock tiles.

## Stage 1
Menu bar app with groups.
