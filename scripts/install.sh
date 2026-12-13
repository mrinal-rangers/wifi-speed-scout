#!/usr/bin/env bash
# One-line installer: downloads the latest release into /Applications.
# Files fetched with curl are not quarantined, so Gatekeeper doesn't block the ad-hoc signed app.
set -euo pipefail

URL="https://github.com/mrinal-rangers/wifi-speed-scout/releases/latest/download/WiFiSpeedScout-macOS.zip"
APP="/Applications/WiFi Speed Scout.app"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

echo "Downloading WiFi Speed Scout…"
curl -fsSL "$URL" -o "$TMP/app.zip"
ditto -x -k "$TMP/app.zip" "$TMP"

if [ -w /Applications ]; then SUDO=""; else SUDO="sudo"; fi
$SUDO rm -rf "$APP" "/Applications/Wi-Fi Speed Scout.app"
$SUDO ditto "$TMP/WiFi Speed Scout.app" "$APP"
$SUDO xattr -dr com.apple.quarantine "$APP" 2>/dev/null || true

echo "Installed to $APP"
open "$APP"
