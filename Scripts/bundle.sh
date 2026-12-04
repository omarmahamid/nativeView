#!/usr/bin/env bash
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$root"

app="$root/build/nativeView.app"
version="0.1.0"

swift build -c release --product nativeView
swift build -c release --product nativeview-mcp
bin="$(swift build -c release --show-bin-path)"

rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp "$bin/nativeView" "$app/Contents/MacOS/nativeView"
cp "$bin/nativeview-mcp" "$app/Contents/MacOS/nativeview-mcp"

cat > "$app/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleIdentifier</key>
    <string>com.nativeview.app</string>
    <key>CFBundleName</key>
    <string>nativeView</string>
    <key>CFBundleDisplayName</key>
    <string>nativeView</string>
    <key>CFBundleExecutable</key>
    <string>nativeView</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>$version</string>
    <key>CFBundleVersion</key>
    <string>$version</string>
    <key>LSMinimumSystemVersion</key>
    <string>14.0</string>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>NSPrincipalClass</key>
    <string>NSApplication</string>
    <key>LSApplicationCategoryType</key>
    <string>public.app-category.finance</string>
</dict>
</plist>
PLIST

codesign --force --sign - --timestamp=none "$app"
codesign --verify --strict "$app"
echo "built $app"
