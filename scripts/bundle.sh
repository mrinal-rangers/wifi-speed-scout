#!/usr/bin/env bash
# Builds a universal (arm64 + x86_64) release binary, wraps it in "WiFi Speed Scout.app",
# and packages it as a drag-to-Applications DMG plus a zip.
#
# Signing:
#   - Default: ad-hoc signature (macOS shows an "Apple could not verify" warning on first launch).
#   - If SIGN_IDENTITY is set (e.g. "Developer ID Application: Name (TEAMID)"), the app and DMG are signed
#     with it using the hardened runtime. If APPLE_ID, APPLE_TEAM_ID and APPLE_APP_PASSWORD are also set,
#     both are notarized by Apple and stapled, so they open with no warning.
#
# Usage: scripts/bundle.sh [version]
set -euo pipefail

cd "$(dirname "$0")/.."
VERSION="${1:-0.0.0-dev}"
VERSION="${VERSION#v}"
BUILD="${GITHUB_RUN_NUMBER:-1}"
NAME="WiFi Speed Scout"
APP="dist/$NAME.app"
DMG="dist/WiFiSpeedScout.dmg"
ZIP="dist/WiFiSpeedScout-macOS.zip"
SIGN_IDENTITY="${SIGN_IDENTITY:-}"

notarize() {
  if [ -n "$SIGN_IDENTITY" ] && [ -n "${APPLE_ID:-}" ] && [ -n "${APPLE_TEAM_ID:-}" ] && [ -n "${APPLE_APP_PASSWORD:-}" ]; then
    echo "Notarizing $1…"
    xcrun notarytool submit "$1" --apple-id "$APPLE_ID" --team-id "$APPLE_TEAM_ID" --password "$APPLE_APP_PASSWORD" --wait
    return 0
  fi
  return 1
}

swift build -c release --arch arm64 --arch x86_64
BIN="$(swift build -c release --arch arm64 --arch x86_64 --show-bin-path)/WiFiSpeedScout"

rm -rf dist
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/WiFiSpeedScout"
sed -e "s/__VERSION__/$VERSION/" -e "s/__BUILD__/$BUILD/" Resources/Info.plist > "$APP/Contents/Info.plist"
plutil -lint "$APP/Contents/Info.plist"
lipo -info "$APP/Contents/MacOS/WiFiSpeedScout"

# App icon: render every size from the 1024px master and pack into an .icns.
ICONSET="$(mktemp -d)/AppIcon.iconset"
mkdir -p "$ICONSET"
for size in 16 32 128 256 512; do
  sips -z $size $size Resources/AppIcon.png --out "$ICONSET/icon_${size}x${size}.png" >/dev/null
  sips -z $((size * 2)) $((size * 2)) Resources/AppIcon.png --out "$ICONSET/icon_${size}x${size}@2x.png" >/dev/null
done
iconutil -c icns "$ICONSET" -o "$APP/Contents/Resources/AppIcon.icns"

if [ -n "$SIGN_IDENTITY" ]; then
  codesign --force --options runtime --timestamp --entitlements Resources/WiFiSpeedScout.entitlements --sign "$SIGN_IDENTITY" "$APP"
else
  codesign --force --sign - "$APP"
fi
codesign --verify --strict --verbose=2 "$APP"

# Notarize the app itself and staple the ticket so it also opens offline after being copied out of the DMG.
if [ -n "$SIGN_IDENTITY" ]; then
  ditto -c -k --keepParent "$APP" dist/notarize.zip
  if notarize dist/notarize.zip; then xcrun stapler staple "$APP"; fi
  rm -f dist/notarize.zip
fi

# Drag-and-drop DMG: custom background with an arrow, app on the left, Applications shortcut on the right.
WORK="$(mktemp -d)"
tiffutil -cathidpicheck Resources/dmg/background.png Resources/dmg/background@2x.png -out "$WORK/background.tiff"
python3 -m venv "$WORK/venv"
"$WORK/venv/bin/pip" install --quiet dmgbuild
rm -f "$DMG"
"$WORK/venv/bin/dmgbuild" -s scripts/dmg_settings.py \
  -D app="$APP" -D background="$WORK/background.tiff" -D icon="$APP/Contents/Resources/AppIcon.icns" \
  "$NAME" "$DMG"
rm -rf "$WORK"

if [ -n "$SIGN_IDENTITY" ]; then
  codesign --force --timestamp --sign "$SIGN_IDENTITY" "$DMG"
  if notarize "$DMG"; then xcrun stapler staple "$DMG"; fi
fi

(cd dist && ditto -c -k --keepParent "$NAME.app" "$(basename "$ZIP")")
echo "Built $DMG and $ZIP"
