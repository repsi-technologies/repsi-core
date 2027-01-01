#!/usr/bin/env bash
# Publish the iPhone web app (Flutter PWA) to my.repsi.app.
#
#   deploy/pwa.sh                  # newest GitHub release's Repsi-pwa.zip
#   deploy/pwa.sh path/to/web.zip  # a zip you built: (cd app/mobile/build/web && zip -r ../web.zip .)
#
# Each release unpacks into its own folder; `current` is switched atomically and the last 5 are kept.
set -euo pipefail

ROOT=/var/www/my.repsi.app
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

# Serve this release's code and assets from /r/$STAMP/ (a URL that never changes, so no browser,
# home-screen app or Cloudflare edge can hold a stale main.dart.js), and stamp the release id
# into index.html for the in-app "new version" check.
BASE="/r/$STAMP/"
python3 - "$DEST" "$STAMP" "$BASE" <<'PYFIX'
import json, pathlib, sys
dest, stamp, base = pathlib.Path(sys.argv[1]), sys.argv[2], sys.argv[3]
boot = dest / "flutter_bootstrap.js"
b = boot.read_text()
marker = "_flutter.loader.load({"
assert marker in b, "flutter_bootstrap.js has no loader call"
b = b.replace(marker, marker + '\n  ' + f'config: {{ entrypointBaseUrl: "{base}", assetBase: "{base}" }},', 1)
boot.write_text(b)
idx = dest / "index.html"
h = idx.read_text()
assert 'src="flutter_bootstrap.js"' in h, "index.html does not load flutter_bootstrap.js"
h = h.replace('src="flutter_bootstrap.js"', f'src="{base}flutter_bootstrap.js"').replace("__REPSI_RELEASE__", stamp).replace("__REPSI_BASE__", base)
idx.write_text(h)
(dest / "release.txt").write_text(stamp + "\n")
# Flutter downloads every font in this list before it shows anything. The icon package ships six
# extra weights (1.4 MB); leave out the ones the app's code never names.
fonts = dest / "assets" / "FontManifest.json"
code = (dest / "main.dart.js").read_text(encoding="utf-8")
kept = [f for f in json.loads(fonts.read_text(encoding="utf-8"))
        if not f["family"].startswith("packages/lucide_icons_flutter/") or f'"{f["family"].split("/")[-1]}"' in code]
fonts.write_text(json.dumps(kept))
# Phones that installed an old build still run its offline-first service worker, which keeps
# serving the old app from its cache. Browsers re-fetch this script on each visit; this version
# deletes every cache, unregisters itself and reloads open tabs onto the current release.
(dest / "flutter_service_worker.js").write_text("""'use strict';
self.addEventListener('install', () => self.skipWaiting());
self.addEventListener('activate', (event) => {
  event.waitUntil((async () => {
    try { for (const key of await caches.keys()) await caches.delete(key); } catch (e) {}
    try { await self.registration.unregister(); } catch (e) {}
    try {
      for (const client of await self.clients.matchAll({ type: 'window' })) {
        if ('navigate' in client) client.navigate(client.url);
      }
    } catch (e) {}
  })());
});
""")
PYFIX

ln -sfn "$DEST" "$ROOT/current.new"
mv -Tf "$ROOT/current.new" "$ROOT/current"
ls -1dt "$ROOT"/releases/* | tail -n +6 | xargs -r rm -rf
echo "my.repsi.app now serves $STAMP"
