#!/usr/bin/env bash
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$root"

app="$root/build/nativeView.app"
dmg="$root/build/nativeView.dmg"
staging="$root/build/dmg-staging"
partial="$root/build/nativeView.partial.dmg"

Scripts/bundle.sh

trap 'rm -rf "$staging" "$partial"' EXIT
rm -rf "$staging" "$partial"
mkdir -p "$staging"
ditto "$app" "$staging/nativeView.app"
ln -s /Applications "$staging/Applications"

hdiutil create -volname nativeView -srcfolder "$staging" -format UDZO -ov "$partial"
hdiutil verify "$partial"
mv -f "$partial" "$dmg"
echo "built $dmg"
