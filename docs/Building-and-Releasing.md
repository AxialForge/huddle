# Building & Releasing

## Build
```bash
./build.sh
```
This builds both targets in release mode, assembles `build/Huddle.app` and signs it with your Developer ID if present, otherwise your Apple Development identity. A stable signature keeps the Accessibility permission across rebuilds.

Install locally:
```bash
pkill -x Huddle; rm -rf /Applications/Huddle.app && cp -R build/Huddle.app /Applications/ && open /Applications/Huddle.app
```

## Package
```bash
./package.sh
```
This makes `build/Huddle.dmg` (Huddle plus an Applications shortcut).

## Release on GitHub
1. Bump `CFBundleShortVersionString` and `CFBundleVersion` in `build.sh`.
2. Write the release notes in `docs/releases/v<version>.md` and update `CHANGELOG.md`, `docs/releases.html` and the version on `docs/index.html`.
3. Run the [Testing Checklist](Testing-Checklist.md).
4. Run `./release.sh`. It builds a universal app, makes `build/release/Huddle.dmg`, `Huddle-<version>.dmg` and `SHA256SUMS.txt`, says whether it's signed and notarized, and prints the `gh release create` command. It publishes nothing itself.
5. Commit and push, then run the printed command to publish the release.

`Huddle.dmg` keeps the same name in every release, so the website's link `releases/latest/download/Huddle.dmg` always gets the newest version.

## The website (GitHub Pages)
The site is `docs/index.html` and `docs/releases.html`, styled by `docs/assets/site.css`, with no outside fonts or scripts. To turn it on once: on GitHub open the repository's **Settings → Pages**, choose **Deploy from a branch**, branch `main`, folder `/docs`. It appears at `https://axialforge.github.io/huddle/` within a minute or two, and updates on every push.

## Signing and notarization (automatic)
When a **Developer ID Application** certificate is in the login keychain, the scripts use it:
- `build.sh` signs the app and its launcher with the hardened runtime and a secure timestamp.
- `package.sh` signs the DMG, sends it to Apple with `notarytool`, waits, and staples the ticket.
- `release.sh` reports "signed with Developer ID and notarized" when `spctl` and `stapler validate` both pass.

One-time setup on a new Mac:
1. Create the certificate. It must be made by the team's Account Holder, on developer.apple.com or in Xcode → Settings → Apple Accounts → Manage Certificates. Put it in the **login** keychain.
2. Make an app-specific password at account.apple.com → Sign-In and Security → App-Specific Passwords.
3. Save the notary login (you're asked for that password):
   ```bash
   xcrun notarytool store-credentials huddle-notary --apple-id APPLE_ID --team-id TEAMID
   ```

The first notarization for a new team can take 20 minutes or more; later ones usually take a few minutes. If Apple rejects a build, `xcrun notarytool log <id> --keychain-profile huddle-notary` says why. For quick local builds without Developer ID, set `HUDDLE_DEV_SIGN=1`.

## Mac App Store
The App Store requires the App Sandbox. Huddle's core features don't work inside it:
- Accessibility monitoring of the Dock
- writing `com.apple.dock` preferences
- generating signed launcher apps

Publishing there would mean dropping the Dock tiles and the hover shelf. Most utilities like this ship notarized from their own website instead.

The **View in App Store** button is ready. Once there is a store page (or a download page), set the link in `Sources/Huddle/SettingsView.swift`:
```swift
static let appStoreURL: URL? = URL(string: "https://apps.apple.com/app/idXXXXXXXXX")
```

## App ID
- The bundle ID is `io.github.axialforge.huddle` (it was `local.huddle.app` before 1.1; settings are copied across on first launch).
