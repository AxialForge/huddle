#!/bin/zsh
# Makes everything a GitHub release needs, without publishing anything:
#   build/release/Huddle.dmg            the download (same name every version, so the
#                                       website's "latest" link always works)
#   build/release/Huddle-<version>.dmg  the same file with the version in its name
#   build/release/SHA256SUMS.txt        checksums people can compare after downloading
# Then prints the command that would publish it. Nothing goes online until you run that.
set -e
cd "$(dirname "$0")"
VERSION=$(grep -A0 'CFBundleShortVersionString' build.sh | sed -E 's/.*<string>([^<]+)<.*/\1/')
NOTES="docs/releases/v$VERSION.md"
[[ -f "$NOTES" ]] || { echo "Missing release notes: $NOTES"; exit 1; }

./package.sh
OUT=build/release
rm -rf "$OUT"; mkdir -p "$OUT"
cp build/Huddle.dmg "$OUT/Huddle.dmg"
cp build/Huddle.dmg "$OUT/Huddle-$VERSION.dmg"
(cd "$OUT" && shasum -a 256 Huddle.dmg "Huddle-$VERSION.dmg" > SHA256SUMS.txt)

# Signed with a Developer ID? (Notarized apps open without a warning.)
if spctl -a -t open --context context:primary-signature build/Huddle.dmg 2>/dev/null \
   && xcrun stapler validate -q build/Huddle.dmg 2>/dev/null; then
  SIGNED="signed with Developer ID and notarized: opens without a warning"
elif codesign -dv --verbose=2 build/Huddle.app 2>&1 | grep -q "Developer ID Application"; then
  SIGNED="signed with Developer ID but NOT notarized: macOS will still warn people"
else
  SIGNED="NOT signed with Developer ID: people will need System Settings -> Privacy & Security -> Open Anyway"
fi

echo ""
echo "Huddle $VERSION is ready in $OUT ($SIGNED)."
cat "$OUT/SHA256SUMS.txt"
echo ""
echo "To publish it (only when you're ready):"
echo "  gh release create v$VERSION $OUT/Huddle.dmg $OUT/Huddle-$VERSION.dmg $OUT/SHA256SUMS.txt \\"
echo "     --title \"Huddle $VERSION\" --notes-file $NOTES"
