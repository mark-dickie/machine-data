#!/bin/bash
# Builds "Machine Data.app" into build/.
# With --install it also replaces the copy in /Applications and starts it without bringing it to the front.
set -euo pipefail
cd "$(dirname "$0")/.."

NAME="Machine Data"
IDENTIFIER="com.cayman.machinedata"
APP="build/$NAME.app"
INSTALLED="/Applications/$NAME.app"
PROGRAM="Contents/MacOS/MachineData"

swift build -c release
BUILT="$(swift build -c release --show-bin-path)/MachineData"

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BUILT" "$APP/$PROGRAM"
cp Support/Info.plist "$APP/Contents/Info.plist"
cp Support/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
# Signed for this Mac only ("-" means without a certificate), with the hardened runtime so no other code can be loaded into the app.
codesign --force --options runtime --sign - "$APP"
echo "Built $APP"

if [[ "${1:-}" == "--install" ]]; then
  # Only a copy of this app is ever replaced. Anything else with the same name is left alone.
  if [[ -e "$INSTALLED" ]]; then
    FOUND="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$INSTALLED/Contents/Info.plist" 2>/dev/null || true)"
    if [[ "$FOUND" != "$IDENTIFIER" ]]; then
      echo "$INSTALLED is not Machine Data, so it was left alone. Move it away and run this again." >&2
      exit 1
    fi
  fi

  # Quit the running copy: ask it first, then stop it. Only your own processes whose command line starts with the
  # installed program are matched, so nothing that merely mentions the app (an editor, a debugger) is touched.
  RUNNING=(-U "$(id -u)" -f "^$INSTALLED/$PROGRAM( |\$)")
  if pgrep "${RUNNING[@]}" >/dev/null; then
    osascript -e "tell application id \"$IDENTIFIER\" to quit" >/dev/null 2>&1 || true
    for _ in 1 2 3 4 5 6 7 8 9 10; do
      pgrep "${RUNNING[@]}" >/dev/null || break
      sleep 0.5
    done
    pkill "${RUNNING[@]}" || true
  fi

  # The new copy goes in beside the old one and the two are then swapped, so a failed copy never leaves the Mac without the app.
  rm -rf "$INSTALLED.new"
  ditto "$APP" "$INSTALLED.new"
  rm -rf "$INSTALLED"
  mv "$INSTALLED.new" "$INSTALLED"
  open -g "$INSTALLED"
  for _ in 1 2 3 4 5 6 7 8 9 10; do
    if pgrep "${RUNNING[@]}" >/dev/null; then
      echo "Installed and started $INSTALLED"
      exit 0
    fi
    sleep 0.5
  done
  echo "Installed $INSTALLED, but it did not start. Open it from the Applications folder." >&2
  exit 1
fi
