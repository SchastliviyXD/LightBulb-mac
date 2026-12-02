#!/bin/bash
# Builds LightBulb.app (universal: Apple Silicon + Intel).
#   ./build.sh            -> build/LightBulb.app
#   ./build.sh install    -> also copies it to /Applications (or ~/Applications) and launches it
set -euo pipefail
cd "$(dirname "$0")"

APP=build/LightBulb.app
rm -rf build && mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"

for arch in arm64 x86_64; do
  swiftc -O -swift-version 5 -parse-as-library \
    -target "$arch-apple-macos15.0" \
    Sources/*.swift -o "build/LightBulb-$arch"
done
lipo -create build/LightBulb-arm64 build/LightBulb-x86_64 -output "$APP/Contents/MacOS/LightBulb"
rm build/LightBulb-arm64 build/LightBulb-x86_64

cp Resources/Info.plist "$APP/Contents/Info.plist"

if swift Resources/make_icon.swift build/AppIcon.iconset 2>/dev/null && iconutil -c icns build/AppIcon.iconset -o "$APP/Contents/Resources/AppIcon.icns"; then
  rm -rf build/AppIcon.iconset
else
  echo "(icon generation skipped)"
fi

codesign --force --sign - "$APP"
echo "Built $(pwd)/$APP"

if [[ "${1:-}" == "install" ]]; then
  DEST=/Applications
  [[ -w "$DEST" ]] || { DEST="$HOME/Applications"; mkdir -p "$DEST"; }
  pkill -x LightBulb 2>/dev/null || true
  rm -rf "$DEST/LightBulb.app"
  cp -R "$APP" "$DEST/"
  open "$DEST/LightBulb.app"
  echo "Installed to $DEST/LightBulb.app"
fi
