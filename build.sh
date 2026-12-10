#!/bin/bash
# BAEKCO Galaxy Mirroring 빌드 → dist/ (macOS .app.zip + Windows .zip)
# © 2027 BAEKCODE (백코드) · Developed by Sunyul Baek
set -euo pipefail
cd "$(dirname "$0")"
VER=$(/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" macos/Info.plist)
APP="dist/BAEKCO Galaxy Mirroring.app"
rm -rf dist build && mkdir -p build "$APP/Contents/MacOS" "$APP/Contents/Resources"

# ── 아이콘 ──
[ -f assets/icon.png ] || python3 scripts/make_icon.py assets/icon.png
ICONSET=build/AppIcon.iconset; mkdir -p "$ICONSET"
for s in 16 32 128 256 512; do
  sips -z $s $s assets/icon.png --out "$ICONSET/icon_${s}x${s}.png" >/dev/null
  sips -z $((s*2)) $((s*2)) assets/icon.png --out "$ICONSET/icon_${s}x${s}@2x.png" >/dev/null
done
iconutil -c icns "$ICONSET" -o "$APP/Contents/Resources/AppIcon.icns"

# ── macOS ──
swiftc -O macos/main.swift -o "$APP/Contents/MacOS/BAEKCOGalaxyMirroring"
cp macos/Info.plist "$APP/Contents/Info.plist"
cp macos/mirror.sh macos/photos.sh "$APP/Contents/Resources/"; chmod +x "$APP/Contents/Resources/"*.sh
cp assets/window-icon.png "$APP/Contents/Resources/window-icon.png"
codesign --force --deep -s - "$APP"
(cd dist && ditto -c -k --keepParent "BAEKCO Galaxy Mirroring.app" "BAEKCO-Galaxy-Mirroring-macOS.zip")

# ── Windows ──
W="build/BAEKCO Galaxy Mirroring"; mkdir -p "$W"
for f in windows/*.ps1; do printf '\xEF\xBB\xBF' > "$W/$(basename "$f")"; cat "$f" >> "$W/$(basename "$f")"; done  # UTF-8 BOM (PowerShell 5.1)
cp windows/*.bat "$W/"; cp assets/icon.ico assets/window-icon.png "$W/"
cp windows/README.txt "$W/README.txt"
(cd build && zip -qrX "../dist/BAEKCO-Galaxy-Mirroring-Windows.zip" "BAEKCO Galaxy Mirroring")

echo "✅ v$VER"; ls -la dist
