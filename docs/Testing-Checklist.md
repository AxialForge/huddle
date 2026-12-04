# Testing Checklist

Mark each item before a release. ✅ = passed in the last full pass (3 Dec 2026), ☐ = not yet tested.

## Groups window
- ✅ Opens at launch and when Huddle is opened again
- ✅ + / − create and delete groups; deleting removes the Dock tile
- ✅ Renaming via the name field updates the Dock label (twice in a row)
- ✅ Colour dots and Show names
- ✅ Add Apps… picker (search, Other Location…)
- ✅ Drag apps into the grid
- ✅ Right-click app menu; Locate… for a missing app
- ✅ Launch All / Quit All

## Suggestions
- ✅ Suggestions list; + creates a group
- ✅ × hides; Show Hidden Suggestions restores

## Dock
- ✅ Add to Dock adds a themed tile with the right label
- ✅ Remove from Dock
- ✅ Click tile opens group
- ✅ Option-click launches all (real Option-click, 3 Dec 2026)
- ✅ Drop app on tile adds it
- ✅ Redrawn icon appears in the Dock after leaving Huddle
- ✅ A Dock label the Dock reset to "Huddle-XXXXXXXX" is put back to the group name at launch
- ✅ Dark style tiles
- ✅ Clear and Tinted styles on real system settings

## Accessibility features
- ✅ Hover shelf, badges, running dots
- ✅ Right-click card
- ✅ Drop panel while dragging
- ✅ "Add to a group?" prompt
- ✅ ⌃⌥1–9
- ✅ Finder window Huddle opened closes on return

## Desktop folders
- ✅ Show on Desktop puts the folder on the desktop, behind app windows
- ✅ Click opens it in place; clicking elsewhere closes it
- ✅ Drag moves it; the position survives a restart
- ✅ Dropping an app on it adds the app
- ✅ Appearance window: colour, size and Show app names save, and the position is kept
- ✅ Every icon style renders (Apps, Folder, Symbol, First App, Your Image) at 0%, 35% and 90% transparency
- ✅ Show on Desktop off then on keeps the folder's position and look
- ✅ Huddle → Settings… (⌘,) and Huddle → Show Tutorial… menu items
- ✅ Choosing an image with the picker (Your Image), Remove, and Reset to Default; unused image copies are deleted
- ✅ Custom colour picker (saves to the folder only; the group's colour is unchanged)
- ✅ Right-click menu shows all items; Rename… opens Appearance with the name selected
- ✅ Escape closes the open folder
- ☐ Unplug and replug a second display (needs a second display)
- ✅ Settings switch hides all folders, and they come back in the same place

## Tutorial
- ✅ Shows by itself on first launch, once
- ✅ Next through all six screens; last screen shows Accessibility status
- ✅ Done closes it; Settings → Show Tutorial… reopens it
- ✅ Arrow keys and Escape (Skip uses the same action as Escape)
- ☐ Set Up All Permissions from the last screen on a Mac without Accessibility (needs a fresh account)

## Settings
- ✅ Opens at the top, fits the screen, scrolls
- ✅ Dragging an edge resizes it, and the size is remembered
- ✅ All toggles persist
- ✅ Set Up All Permissions (Accessibility already allowed; a fresh account is still untested)
- ☐ About: Visit Website, Releases and updates, Source code on GitHub and Report a problem open the right pages
