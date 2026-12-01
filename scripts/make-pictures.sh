#!/bin/bash
# Draws the pictures used in README.md into docs/images/.
# The app draws them itself from example readings, so they show nothing about the Mac they were drawn on.
# Needs the app built first (scripts/build-app.sh) and ImageMagick (brew install imagemagick).
set -euo pipefail
cd "$(dirname "$0")/.."

PROGRAM="build/Machine Data.app/Contents/MacOS/MachineData"
OUT="docs/images"

if [[ ! -x "$PROGRAM" ]]; then
  echo "Build the app first: scripts/build-app.sh" >&2
  exit 1
fi
if ! command -v magick >/dev/null; then
  echo "ImageMagick is needed: brew install imagemagick" >&2
  exit 1
fi

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
mkdir -p "$OUT"

# The panel's corners are rounded by 20 points and the pictures are twice life size, so 40 dots are rounded off each corner.
rounded() {
  magick "$1" \
    \( +clone -alpha extract \
       -draw 'fill black polygon 0,0 0,40 40,0 fill white circle 40,40 40,0' \
       \( +clone -flip \) -compose Multiply -composite \
       \( +clone -flop \) -compose Multiply -composite \) \
    -alpha off -compose CopyOpacity -composite "$2"
}

"$PROGRAM" --picture "$WORK/calm.png" --example calm --backdrop 232
"$PROGRAM" --picture "$WORK/working-hard.png" --example working-hard --dark --backdrop 38
"$PROGRAM" --picture "$WORK/settings.png" --example calm --settings-open --show processor,graphics,memory,network --backdrop 232

rounded "$WORK/calm.png" "$OUT/panel-calm.png"
rounded "$WORK/working-hard.png" "$OUT/panel-working-hard.png"

# Only the settings at the foot of the panel are kept from the third picture.
magick "$WORK/settings.png" -gravity south -crop 760x478+0+0 +repage "$WORK/settings-foot.png"
rounded "$WORK/settings-foot.png" "$OUT/settings.png"

cp "$WORK/calm.readout.png" "$OUT/readout-calm.png"
cp "$WORK/working-hard.readout.png" "$OUT/readout-working-hard.png"
cp "$WORK/settings.readout.png" "$OUT/readout-four-parts.png"

echo "Wrote the pictures to $OUT"
