#!/usr/bin/env bash
# Installs the built DMG like a user would, launches the app and fails if it isn't still running.
set -uo pipefail

NAME="WiFi Speed Scout"
OUT=dist/smoke
mkdir -p "$OUT"

MNT="$(mktemp -d)"
hdiutil attach dist/WiFiSpeedScout.dmg -nobrowse -readonly -mountpoint "$MNT"
ls -la "$MNT" | tee "$OUT/dmg-contents.txt"
rm -rf "/Applications/$NAME.app"
ditto "$MNT/$NAME.app" "/Applications/$NAME.app"
hdiutil detach "$MNT"

APP="/Applications/$NAME.app"
codesign -dvvv "$APP" 2>&1 | tee "$OUT/codesign.txt"
codesign --verify --deep --strict --verbose=2 "$APP" 2>&1 | tee -a "$OUT/codesign.txt"
file "$APP/Contents/MacOS/WiFiSpeedScout" | tee -a "$OUT/codesign.txt"
otool -L "$APP/Contents/MacOS/WiFiSpeedScout" | tee -a "$OUT/codesign.txt"

open "$APP" --args --open-panel 2>&1 | tee "$OUT/open.txt"
sleep 20
screencapture -x "$OUT/screen.png" || true
ps axo pid,stat,command | grep -i '[W]iFiSpeedScout' | tee "$OUT/process.txt"
log show --last 2m --style compact --predicate 'process == "WiFiSpeedScout" OR eventMessage CONTAINS "WiFiSpeedScout"' > "$OUT/system.log" 2>&1 || true
cp ~/Library/Logs/DiagnosticReports/*WiFiSpeedScout* "$OUT/" 2>/dev/null || true

if pgrep -x WiFiSpeedScout >/dev/null; then
  echo "App is running."
  pkill -x WiFiSpeedScout || true
else
  echo "::error::App is not running 20s after launch"
  tail -n 80 "$OUT/system.log"
  for f in "$OUT"/*.ips; do [ -f "$f" ] && head -c 6000 "$f"; done
  exit 1
fi
