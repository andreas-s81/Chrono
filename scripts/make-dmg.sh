#!/bin/sh
# Packs a built Chrono.app into a compressed disk image with an /Applications shortcut.
# Usage: scripts/make-dmg.sh <Chrono.app> <output.dmg>
set -eu
app="${1:?usage: make-dmg.sh <Chrono.app> <output.dmg>}"
dmg="${2:?usage: make-dmg.sh <Chrono.app> <output.dmg>}"
[ -d "$app" ] || { echo "error: no app bundle at $app" >&2; exit 1; }

staging="$(mktemp -d)"
trap 'rm -rf "$staging"' EXIT
ditto "$app" "$staging/$(basename "$app")" # ditto keeps the code signature intact
ln -s /Applications "$staging/Applications"

rm -f "$dmg"
# hdiutil sometimes fails with "Resource busy" on a hosted runner: retry a few times.
attempt=1
until hdiutil create -quiet -volname Chrono -srcfolder "$staging" -format UDZO -ov "$dmg"; do
    [ "$attempt" -lt 3 ] || { echo "error: hdiutil failed $attempt times" >&2; exit 1; }
    attempt=$((attempt + 1))
    sleep 5
done
echo "Wrote $dmg"
