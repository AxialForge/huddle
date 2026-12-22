#!/bin/zsh
# Builds Huddle and wraps it into build/Huddle.app
set -e
cd "$(dirname "$0")"
# Universal: runs natively on Apple silicon and Intel Macs.
swift build -c release --arch arm64 --arch x86_64
BIN=$(swift build -c release --arch arm64 --arch x86_64 --show-bin-path)
APP=build/Huddle.app
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS"
mkdir -p "$APP/Contents/Resources"
cp "$BIN/Huddle" "$APP/Contents/MacOS/Huddle"
cp "$BIN/HuddleLauncher" "$APP/Contents/Resources/HuddleLauncher"
# The debug symbols name every source file with its full path, which has the builder's user name in it.
strip -S "$APP/Contents/MacOS/Huddle" "$APP/Contents/Resources/HuddleLauncher"
cp Resources/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleName</key><string>Huddle</string>
  <key>CFBundleIdentifier</key><string>io.github.axialforge.huddle</string>
  <key>CFBundleExecutable</key><string>Huddle</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>1.1.1</string>
  <key>CFBundleVersion</key><string>13</string>
  <key>LSMinimumSystemVersion</key><string>14.0</string>
  <key>LSUIElement</key><true/>
  <key>CFBundleIconFile</key><string>AppIcon</string>
  <key>LSApplicationCategoryType</key><string>public.app-category.productivity</string>
  <key>NSHumanReadableCopyright</key><string>© 2026 AxialForge</string>
  <key>CFBundleURLTypes</key><array><dict>
    <key>CFBundleURLName</key><string>io.github.axialforge.huddle</string>
    <key>CFBundleURLSchemes</key><array><string>huddle</string></array>
  </dict></array>
</dict></plist>
PLIST
# Signing, best first:
#   1. Developer ID Application: for sharing. Hardened runtime + secure timestamp,
#      which notarization requires. (Set HUDDLE_DEV_SIGN=1 to skip it for quick local builds.)
#   2. Apple Development: local builds; keeps the Accessibility permission across rebuilds.
#   3. Ad-hoc.
IDS=$(security find-identity -v -p codesigning)
DEVID=$(print -r -- "$IDS" | awk -F'"' '/Developer ID Application/{print $2; exit}')
if [[ -n "$DEVID" && -z "$HUDDLE_DEV_SIGN" ]]; then
  SIGN=(--options runtime --timestamp --sign "$DEVID")
  echo "Signing with $DEVID"
else
  IDENTITY=$(print -r -- "$IDS" | awk '/Apple Development/{print $2; exit}')
  SIGN=(--sign "${IDENTITY:--}")
fi
codesign --force "${SIGN[@]}" "$APP/Contents/Resources/HuddleLauncher"
codesign --force "${SIGN[@]}" "$APP"
# Tell macOS about the huddle:// link scheme
/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f "$APP"
echo "Built $APP"
