#!/usr/bin/env bash
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$root"

app="${TICKWISE_APP:-$root/build/Tickwise.app}"
dmg="$root/build/Tickwise.dmg"
staging="$root/build/dmg-staging"
partial="$root/build/Tickwise.partial.dmg"

Scripts/bundle.sh

trap 'rm -rf "$staging" "$partial"' EXIT
rm -rf "$staging" "$partial"
mkdir -p "$staging"
ditto "$app" "$staging/Tickwise.app"
ln -s /Applications "$staging/Applications"

hdiutil create -volname Tickwise -srcfolder "$staging" -format UDZO -ov "$partial"
hdiutil verify "$partial"
mv -f "$partial" "$dmg"
echo "built $dmg"
