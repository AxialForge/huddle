# Troubleshooting

**Huddle doesn't seem to open.** The menu bar icon may be behind the notch. Open Huddle again from Finder or Spotlight and the window appears.

**Hovering a tile does nothing.** Check Settings → Permissions. If Accessibility shows as off, click Set Up All Permissions and turn Huddle on in System Settings. If it already shows on after a reinstall, remove Huddle from the Accessibility list with −, then add it again.

**The Dock tile shows an old icon or name.** Huddle refreshes the Dock when you leave Huddle or close its window. To force it, switch to another app. Or run:

```bash
killall Dock
```

**The tile shows "Huddle-XXXXXXXX".** Rename the group (press Return), or click Remove from Dock, then Add to Dock.

**An app shows "(missing)".** It was moved or deleted. Right-click it and choose Locate…

**Clicking the tile doesn't open the group.** Make sure Huddle is in /Applications and has been opened once, so macOS knows it handles `huddle://` links.

**The Dock restarted.** That's expected when you add, remove, rename or restyle a tile. It takes about a second.

**Start fresh.** Quit Huddle, remove its tiles from the Dock, then delete `~/Library/Application Support/Huddle`.
