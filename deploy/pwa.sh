#!/usr/bin/env bash
# Publish the iPhone web app (Flutter PWA) to app.repsi.app.
#
#   deploy/pwa.sh                  # newest GitHub release's Repsi-pwa.zip
#   deploy/pwa.sh path/to/web.zip  # a zip you built: (cd app/mobile/build/web && zip -r ../web.zip .)
#
# Each release unpacks into its own folder; `current` is switched atomically and the last 5 are kept.
set -euo pipefail

ROOT=/var/www/app.repsi.app
REPO=repsi-technologies/repsi-core
STAMP=$(date -u +%Y%m%dT%H%M%SZ)
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT

if [ $# -ge 1 ]; then
  cp "$1" "$TMP/pwa.zip"
else
  curl -fsSL -o "$TMP/pwa.zip" "https://github.com/$REPO/releases/latest/download/Repsi-pwa.zip"
fi

sudo install -d -o "$(id -un)" -g "$(id -gn)" -m 755 "$ROOT" "$ROOT/releases"
DEST="$ROOT/releases/$STAMP"
mkdir -p "$DEST"
python3 -c "import sys, zipfile; zipfile.ZipFile(sys.argv[1]).extractall(sys.argv[2])" "$TMP/pwa.zip" "$DEST"
test -f "$DEST/index.html" || { echo "index.html missing from the zip"; exit 1; }

ln -sfn "$DEST" "$ROOT/current.new"
mv -Tf "$ROOT/current.new" "$ROOT/current"
ls -1dt "$ROOT"/releases/* | tail -n +6 | xargs -r rm -rf
echo "app.repsi.app now serves $STAMP"
