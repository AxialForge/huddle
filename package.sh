#!/bin/zsh
# Builds Huddle and makes build/Huddle.dmg (drag Huddle to Applications to install).
set -e
cd "$(dirname "$0")"
./build.sh
APP=build/Huddle.app
# Raw bytes, because `strings` skips parts of a program file.
LC_ALL=C grep -rqaE "/Users/|$(id -un)" "$APP/Contents/MacOS" "$APP/Contents/Resources" "$APP/Contents/Info.plist" && { echo "The app contains a path or user name from this Mac."; exit 1; }
STAGE=build/dmg
rm -rf "$STAGE" build/Huddle.dmg
mkdir -p "$STAGE"
cp -R build/Huddle.app "$STAGE/"
ln -s /Applications "$STAGE/Applications"
hdiutil create -volname Huddle -srcfolder "$STAGE" -ov -format UDZO build/Huddle.dmg >/dev/null
rm -rf "$STAGE"
echo "Made build/Huddle.dmg"

# With a Developer ID: sign the DMG, send it to Apple to notarize, and staple the ticket
# so it opens without a warning even offline. One-time setup (you type the password):
#   xcrun notarytool store-credentials huddle-notary --apple-id <your Apple ID> --team-id <team ID>
DEVID=$(security find-identity -v -p codesigning | awk -F'"' '/Developer ID Application/{print $2; exit}')
if [[ -n "$DEVID" && -z "$HUDDLE_DEV_SIGN" ]]; then
  codesign --force --timestamp --sign "$DEVID" build/Huddle.dmg
  PROFILE=${NOTARY_PROFILE:-huddle-notary}
  echo "Sending to Apple for notarization (usually a few minutes)…"
  if xcrun notarytool submit build/Huddle.dmg --keychain-profile "$PROFILE" --wait; then
    xcrun stapler staple build/Huddle.dmg
    echo "Notarized and stapled build/Huddle.dmg"
  else
    echo "Notarization failed or the '$PROFILE' profile isn't set up."
    echo "  Set it up:  xcrun notarytool store-credentials $PROFILE --apple-id <Apple ID> --team-id <team ID>"
    echo "  See why:    xcrun notarytool log <submission id> --keychain-profile $PROFILE"
    exit 1
  fi
fi
