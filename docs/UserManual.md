# Huddle User Manual

## 1. Getting started
1. Drag Huddle to **Applications** and open it. The Groups window opens.
2. Huddle also lives in the menu bar (the 2×2 grid icon). On Macs with a notch the icon can be hidden; open Huddle again from Finder, Spotlight or Launchpad to bring up the window.
3. Click the **gear** at the bottom of the sidebar, then **Set Up All Permissions**. This turns on Accessibility, which the hover shelf, drop panel and right-click card need. It also sets Huddle to open at login.

### The tutorial
The first time you open Huddle, a six-screen tutorial walks you through groups, the Dock, desktop folders and permissions. Use **Next**, **Back** or the arrow keys; **Skip** closes it. Replay it any time from **Settings → Help → Show Tutorial…** the menu bar menu, or **Huddle → Show Tutorial…**. **Huddle → Settings…** (⌘,) opens Settings.

![Tutorial](images/tutorial.png)

## 2. The Groups window
![Groups window](images/groups-window.png)

- **Sidebar.** Your groups, with how many apps each holds. Drag to reorder. **+** makes a group, **−** deletes the selected one, and the gear opens Settings.
- **Name field.** Type a name and press Return. The Dock label updates when you finish.
- **Add to Dock** (top right). Puts the group in the Dock as its own icon. Once it's there, the button shows a green **In Dock** label.
- **Colour dots.** Pick the group's colour. It tints the Dock tile.
- **Show names.** Shows app names under the icons in the shelf.
- **App grid.** Click an app to open it. Right-click for Open, Show in Finder, Move Left/Right, Remove from Group, or **Locate…** if the app was moved or deleted.
- **Dock tile bar.** Shows the tile's status, plus **Show in Finder** and **Remove from Dock**.
- **Footer.** Add Apps…, Launch All, Quit All, and Delete Group.

### Adding apps
- Click **Add Apps…** to pick from every installed app, with search. Use **Other Location…** for apps elsewhere.

![App picker](images/app-picker.png)

- Or drag apps from Finder into the grid.
- Or drop apps on the group's Dock tile.

## 3. Suggestions
Under **Suggestions** in the sidebar, Huddle offers groups made from the apps you have installed, such as Developer, Creative or Office.
- Click **+** on a suggestion to create it.
- Click **×** to hide it. **Settings → Show Hidden Suggestions** brings hidden ones back.
- A suggestion needs at least three apps, and apps already in a group are not suggested again.

## 4. Using groups from the Dock
| Action | Result |
|---|---|
| Hover the tile | The shelf opens above it |
| Click the tile | The Groups window opens on that group |
| Option-click the tile | Every app in the group launches |
| Drop apps on the tile | They are added to the group |
| ⌃⌥1 … ⌃⌥9 | Group 1–9's shelf opens at the pointer |

![Hover shelf](images/hover-shelf.png)

The shelf shows red notification badges copied from the Dock, and a dot under running apps. **Open** in the shelf opens the group.

### Adding from the Dock itself
- **Drop panel.** While you drag an app toward the Dock, a panel of your groups appears above it. Drop on a group, or on **Create Group**.
- **"Add to a group?"** When you add a new app to the Dock, Huddle offers to put it in a group.
- **Right-click card.** Right-click an app in the Dock and a Huddle card appears beside the menu.

![Right-click card](images/right-click-card.png)

## 5. Desktop folders
Click **Show on Desktop** at the top of a group to put it on your desktop as a folder. It sits above your desktop icons and behind your windows, on every Space.
- **Click** the folder to open it in place, as a panel of its apps. Click an app to open it, or **Launch All**. Click anywhere else, or press Escape, to close it.
- **Drag** the folder to move it. Huddle remembers where it sits. If its display is unplugged, the folder shows on the main display and goes back when the display returns, unless you move it in the meantime.
- **Drop apps** on the folder to add them to the group.
- **Right-click** for Open, Launch All, Rename…, Appearance…, Edit Group… and Remove from Desktop.
- Turning **Show on Desktop** off only hides the folder: turn it back on and it returns where it was, looking the same.

### Folder appearance
Right-click a folder and choose **Appearance…**, or click **Appearance…** next to Show names in the Groups window (it appears while the group is on the desktop). These options are for desktop folders only; Dock tiles keep following the macOS icon style.

![Folder styles](images/desktop-folder-styles.png)

| Option | Choices |
|---|---|
| Name | The group's name, used everywhere |
| Colour | Seven presets or any custom colour |
| Transparency | 0% (solid) to 90% (almost clear glass) |
| Icon | Apps (the first four), Folder, Symbol (16 to pick from), First App, Your Image |
| Size | Small, Medium, Large |
| Show app names when open | Names under the apps in the open folder |

**Your Image** copies the picture into Huddle's data folder, so you can move or delete the original. **Reset to Default** restores the look but keeps the folder where it is.
- **Settings → Desktop → Show groups on the desktop** hides or shows all folders at once.

## 6. Tile styles
Dock tiles follow **System Settings → Appearance → Icon & widget style**:

![Tile styles](images/tile-styles.png)

When the style changes, Huddle redraws the tiles and the Dock restarts once. After you edit a group's apps or colour, Huddle waits until you leave Huddle, then refreshes the Dock once. Turn off **Settings → Tiles match the macOS icon style** to always use the Default style.

## 7. Settings
The Settings window can be resized and scrolls, so it fits any screen. It remembers its size and position.

![Settings](images/settings.png)

| Section | Setting | Effect |
|---|---|---|
| Permissions | Set Up All Permissions | Asks for Accessibility and turns on Open at login |
| | Open Privacy & Security | Opens System Settings at the right page |
| General | Open Huddle at login | Starts Huddle when you log in |
| | Shortcuts ⌃⌥1 to ⌃⌥9 | Open each group's shelf |
| | Close Finder windows Huddle opened | Closes them when you return to Huddle |
| Dock | Tiles match the macOS icon style | Default/Dark/Clear/Tinted tiles |
| | Hover shelf | Shelf on hover |
| | Drop panel | Panel while dragging to the Dock |
| | Card beside the Dock menu | Right-click card |
| | Ask when an app is added to the Dock | "Add to a group?" prompt |
| Desktop | Show groups on the desktop | Shows or hides all desktop folders |
| Battery | Energy use | How much energy Huddle uses, measured by macOS |
| | Save power on battery | Checks the Dock every 15 s instead of 3 s when unplugged |
| Help | Show Tutorial… | Replays the walkthrough |
| About | Visit Website, plus links to Releases and updates, Source code on GitHub and Report a problem | Opens in your web browser |
| | Data folder | Where groups and tiles are kept |

## 8. Removing Huddle
1. In each group, click **Remove from Dock**.
2. Quit Huddle from the menu bar and drag it to the Bin.
3. Optionally delete `~/Library/Application Support/Huddle`.
