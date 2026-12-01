#!/bin/bash
# Turns the icon drawing (Support/icon-source/app-icon.svg) into Support/AppIcon.icns.
set -euo pipefail
cd "$(dirname "$0")/.."

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
SET="$WORK/AppIcon.iconset"
mkdir -p "$SET"

magick -background none -density 96 Support/icon-source/app-icon.svg -resize 1024x1024 "$WORK/full.png"
for size in 16 32 128 256 512; do
  sips -z "$size" "$size" "$WORK/full.png" --out "$SET/icon_${size}x${size}.png" >/dev/null
  sips -z "$((size * 2))" "$((size * 2))" "$WORK/full.png" --out "$SET/icon_${size}x${size}@2x.png" >/dev/null
done
iconutil -c icns "$SET" -o Support/AppIcon.icns
echo "Wrote Support/AppIcon.icns"
