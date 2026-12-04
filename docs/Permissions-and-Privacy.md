# Permissions & Privacy

| Permission | Why | Without it |
|---|---|---|
| **Accessibility** | Reads where Dock icons are and their badges, notices hovers, drags and right-clicks near the Dock, and closes Finder windows Huddle opened | Groups, Dock tiles and the window still work. No hover shelf, drop panel, right-click card or Finder closing |
| **Open at login** (Login Items) | Starts Huddle with your Mac | Open Huddle yourself |

Huddle also edits the Dock's own settings (`com.apple.dock`) to add, rename or remove its tiles, then restarts the Dock. That needs no permission.

## Data
- Everything stays on your Mac, in `~/Library/Application Support/Huddle/`:
  - `groups.json`: your groups
  - `Launchers/`: one small app per Dock tile
- Settings are saved in `~/Library/Preferences/io.github.axialforge.huddle.plist`.
- Huddle makes no network connections, collects no analytics and has no account.
- Accessibility is used only to read the Dock and press the close button of Finder windows Huddle itself opened. Huddle never reads what you type or other apps' content.
