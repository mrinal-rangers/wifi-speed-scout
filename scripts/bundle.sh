#!/usr/bin/env bash
# Builds a universal (arm64 + x86_64) release binary and wraps it in an ad-hoc signed .app bundle.
# Usage: scripts/bundle.sh [version]
set -euo pipefail

cd "$(dirname "$0")/.."
VERSION="${1:-0.0.0-dev}"
VERSION="${VERSION#v}"
BUILD="${GITHUB_RUN_NUMBER:-1}"
APP="dist/Wi-Fi Speed Scout.app"

swift build -c release --arch arm64 --arch x86_64
BIN="$(swift build -c release --arch arm64 --arch x86_64 --show-bin-path)/WiFiSpeedScout"

rm -rf dist
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/WiFiSpeedScout"
sed -e "s/__VERSION__/$VERSION/" -e "s/__BUILD__/$BUILD/" Resources/Info.plist > "$APP/Contents/Info.plist"
plutil -lint "$APP/Contents/Info.plist"

codesign --force --deep --sign - "$APP"
codesign --verify --verbose "$APP"
lipo -info "$APP/Contents/MacOS/WiFiSpeedScout"

(cd dist && ditto -c -k --keepParent "Wi-Fi Speed Scout.app" "WiFiSpeedScout-macOS.zip")
echo "Built dist/WiFiSpeedScout-macOS.zip"
