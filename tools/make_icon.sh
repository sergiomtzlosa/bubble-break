#!/bin/bash
# Builds BubbleBreak/Assets.xcassets/AppIcon.appiconset from tools/make_icon.swift.
set -euo pipefail
cd "$(dirname "$0")/.."

OUT="BubbleBreak/Assets.xcassets/AppIcon.appiconset"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
mkdir -p "$OUT"

xcrun swift tools/make_icon.swift "$TMP/icon_1024.png"

# name  pixels
sizes=(
  "icon_16x16.png 16"
  "icon_16x16@2x.png 32"
  "icon_32x32.png 32"
  "icon_32x32@2x.png 64"
  "icon_128x128.png 128"
  "icon_128x128@2x.png 256"
  "icon_256x256.png 256"
  "icon_256x256@2x.png 512"
  "icon_512x512.png 512"
  "icon_512x512@2x.png 1024"
)
for entry in "${sizes[@]}"; do
  set -- $entry
  sips -z "$2" "$2" "$TMP/icon_1024.png" --out "$OUT/$1" >/dev/null
done

mkdir -p "$TMP/AppIcon.iconset"
cp "$OUT/icon_16x16.png" "$TMP/AppIcon.iconset/icon_16x16.png"
cp "$OUT/icon_16x16@2x.png" "$TMP/AppIcon.iconset/icon_16x16@2x.png"
cp "$OUT/icon_32x32.png" "$TMP/AppIcon.iconset/icon_32x32.png"
cp "$OUT/icon_32x32@2x.png" "$TMP/AppIcon.iconset/icon_32x32@2x.png"
cp "$OUT/icon_128x128.png" "$TMP/AppIcon.iconset/icon_128x128.png"
cp "$OUT/icon_128x128@2x.png" "$TMP/AppIcon.iconset/icon_128x128@2x.png"
cp "$OUT/icon_256x256.png" "$TMP/AppIcon.iconset/icon_256x256.png"
cp "$OUT/icon_256x256@2x.png" "$TMP/AppIcon.iconset/icon_256x256@2x.png"
cp "$OUT/icon_512x512.png" "$TMP/AppIcon.iconset/icon_512x512.png"
cp "$OUT/icon_512x512@2x.png" "$TMP/AppIcon.iconset/icon_512x512@2x.png"
mkdir -p BubbleBreak/Resources
iconutil -c icns "$TMP/AppIcon.iconset" -o BubbleBreak/Resources/AppIcon.icns

echo "Icon assets written to $OUT and BubbleBreak/Resources/AppIcon.icns"
