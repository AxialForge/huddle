# Architecture

Swift package, two executables:

| Target | Role |
|---|---|
| `Huddle` | Menu bar app (SwiftUI and AppKit, `LSUIElement`). Owns groups, windows, Dock watching |
| `HuddleLauncher` | Tiny app copied once per group. It is the Dock tile |

## Sources/Huddle
| File | Contents |
|---|---|
| `HuddleApp.swift` | `@main`, `AppDelegate` (URL handler, windows, activation policy, notifications), menu bar menu |
| `Model.swift` | `AppRef`, `HuddleGroup`, colour palette |
| `GroupStore.swift` | Saved groups and settings, tile building, pending Dock refresh, launch/quit, Finder window closing |
| `DockTiles.swift` | Builds launcher bundles, edits `com.apple.dock persistent-apps`, `TileTheme`, `IconRenderer` |
| `DockWatcher.swift` | Accessibility reading of the Dock, mouse monitors, theme watching, new-Dock-app detection |
| `Panels.swift` | Non-activating floating panels: hover shelf, drop panel, ask/right-click card |
| `Views.swift` | Groups window |
| `AppPickerView.swift` | App picker sheet, suggestions sidebar section |
| `AppCatalog.swift` | Installed-app scan, categorising, suggestions |
| `SettingsView.swift` | Settings, permissions helper, App Store link |
| `HotKeys.swift` | Carbon ⌃⌥1–9 hotkeys |

## Dock tiles
1. `DockTiles.build` copies `HuddleLauncher` into `Launchers/Huddle-<id8>.app`. It writes:
   - an `Info.plist` with `HuddleGroupID` and document types that accept apps,
   - a localized display name,
   - an `.icns` drawn by `IconRenderer` in the current `TileTheme`.
   It then signs the bundle ad hoc and registers it with Launch Services.
2. `addToDock` appends a `file-tile` entry with a `file-label`, then runs `killall Dock`.
3. The Dock caches an icon inside its entry. `refreshInDock` replaces the entries of redrawn tiles with fresh ones and restarts the Dock once. This runs:
   - right away after a theme change,
   - otherwise when Huddle resigns active or its last window closes.
4. The launcher sends `huddle://open|launchall|add?group=<uuid>[&path=…]` to the main app, which routes it in `AppDelegate.route`.

## Hover and drop
`DockWatcher` reads the Dock's AX list items (frame, URL, `AXStatusLabel` badge) and matches tiles by bundle URL. Global `NSEvent` monitors for move, drag and right-click drive the panels. Panels are `FloatingPanel`s (`.nonactivatingPanel`, level `.popUpMenu`), so they never steal focus.

## Theme
`TileTheme.current()` reads `AppleIconAppearanceTheme` and `AppleInterfaceStyle` from the global domain. A signature is saved under `tileThemeSignature`. It is checked at launch, on `AppleInterfaceThemeChangedNotification`, and every 3 seconds.
