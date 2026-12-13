# WiFi Speed Scout

**See how fast each of your saved Wi-Fi networks really is — before you commit to one.**

WiFi Speed Scout is a small, open-source macOS menu bar app that finds every nearby Wi-Fi network you already have a password for, briefly joins each one, measures its real internet speed, and then puts you back on the network you started on. Each network shows a loader while it is being tested, followed by download / upload / ping results, and the fastest one gets a **Fastest** badge.

[![Build](https://github.com/mrinal-rangers/wifi-speed-scout/actions/workflows/build.yml/badge.svg)](https://github.com/mrinal-rangers/wifi-speed-scout/actions/workflows/build.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)
![macOS 13+](https://img.shields.io/badge/macOS-13%2B-lightgrey)

```
┌──────────────────────────────────────────────────────────────┐
│ ◉ WiFi Speed Scout                         ⟳   [ Test All ] │
│   Saved networks in range                                    │
├──────────────────────────────────────────────────────────────┤
│ 📶 Home-5G  🔒 Connected            ↓ 412 Mbps  ↑ 38.2 Mbps  │
│    5 GHz · -48 dBm                                  9 ms ping │
│ 📶 Office   🔒 Fastest              ↓ 655 Mbps  ↑ 220 Mbps   │
│    6 GHz · -55 dBm                                  4 ms ping │
│ 📶 Cafe-Guest 🔒                    ◌ Testing download        │
│    2.4 GHz · -71 dBm                                          │
│ 📶 Neighbour-Shared 🔒              🕒 Queued                 │
├──────────────────────────────────────────────────────────────┤
│ ◌ Testing Cafe-Guest…                                        │
└──────────────────────────────────────────────────────────────┘
```

## Download

➡️ **[Download WiFi Speed Scout (DMG)](https://github.com/mrinal-rangers/wifi-speed-scout/releases/latest/download/WiFiSpeedScout.dmg)**. It's a universal binary for Apple silicon and Intel and needs macOS 13 Ventura or later.

A [zip](https://github.com/mrinal-rangers/wifi-speed-scout/releases/latest/download/WiFiSpeedScout-macOS.zip) is also available, and every commit's build is on the [Actions tab](https://github.com/mrinal-rangers/wifi-speed-scout/actions/workflows/build.yml).

## Install

1. Open **WiFiSpeedScout.dmg**.
2. Drag **WiFi Speed Scout** onto the **Applications** folder shortcut.
3. Launch it from Applications or Launchpad. A speedometer icon appears in the menu bar (top-right of the screen). Click it to open the panel. There is no Dock icon or window. The app adds itself to **Open at login** on first launch, so the icon stays in the menu bar after restarts. Untick **Open at login** in the panel to turn this off, or click **Quit** to close the app.

### "Apple could not verify…" on first launch

macOS shows this for any downloaded app that Apple hasn't **notarized**. Notarization requires a paid Apple Developer account; the build pipeline already supports it (see [Signing & notarization](#signing--notarization)), and once it's enabled the warning disappears. Until then, after clicking **Done** (not *Move to Bin*):

- **macOS 15 Sequoia and later:** **System Settings → Privacy & Security** → scroll to *"WiFi Speed Scout" was blocked* → **Open Anyway** → enter your password. You only need to do this once.
- **macOS 13–14:** right-click the app → **Open** → **Open**.
- **Or skip the warning entirely** with the one-line installer (files fetched by `curl` aren't quarantined; [see the script](scripts/install.sh)):

  ```bash
  curl -fsSL https://raw.githubusercontent.com/mrinal-rangers/wifi-speed-scout/main/scripts/install.sh | bash
  ```
## How it works

macOS cannot measure a network's internet throughput without actually being connected to it — signal strength alone says nothing about the speed of the line behind the router. So WiFi Speed Scout does the honest thing:

1. **Scan** for nearby networks with CoreWLAN.
2. **Filter** to networks that have saved credentials on this Mac (CoreWLAN profiles + `networksetup -listpreferredwirelessnetworks`), plus the one you're on.
3. For each network (the current one is tested first, without switching):
   1. **Join** it using the password saved in your keychain. If it can't be read, you're asked for it once (kept in memory only).
   2. **Wait** for the internet to become reachable (DHCP / captive portals).
   3. **Measure** latency (median of several requests), download (25 MB) and upload (8 MB) against Cloudflare's public speed-test endpoints (`speed.cloudflare.com`).
4. **Reconnect** you to the network you started on.

While a network is being joined or measured its row shows a spinner with the current phase; results stay on screen until you test again. You can stop a run at any time — you'll still be reconnected.

> ⚠️ Testing temporarily switches your Wi-Fi, so active calls or downloads will drop for a few seconds per network. Each full test uses roughly 35 MB of data per network.

## Permissions

| Permission | Why |
| --- | --- |
| **Location Services** | Since macOS 14, Apple only reveals Wi-Fi network names (SSIDs) to apps with Location access. The app never reads or stores your location. Grant it in the in-app banner or under *System Settings → Privacy & Security → Location Services*. |
| **Keychain access** | Wi-Fi passwords live in the System keychain. When the app joins a network, macOS shows its own dialog asking for your login/admin password to allow access. Choose **Always Allow** to avoid repeat prompts. If you deny it, the app asks you for the Wi-Fi password instead. |
| **Network** | Outgoing HTTPS to `speed.cloudflare.com` to run the speed test. No analytics, no other servers. |

## Build from source

Requires Xcode 15+ (Swift 5.9) on macOS 13+.

```bash
git clone https://github.com/mrinal-rangers/wifi-speed-scout.git
cd wifi-speed-scout
swift test                    # unit tests for the core logic
bash scripts/bundle.sh 1.0.0  # builds dist/WiFi Speed Scout.app, WiFiSpeedScout.dmg and a zip
open "dist/WiFi Speed Scout.app"
```

> Run the bundled `.app`, not `swift run` — the Location permission prompt needs the `Info.plist` that only the bundle has.

### Project layout

```
Sources/
  WiFiSpeedScoutCore/   # platform-neutral logic: speed test, network filtering, math (unit-tested)
  WiFiSpeedScout/       # SwiftUI app: CoreWLAN wrapper, Location permission, view model, views
Tests/                  # XCTest suite for the core module
Resources/Info.plist    # bundle metadata + Location usage strings
scripts/bundle.sh       # universal build, .app bundling and ad-hoc codesigning
.github/workflows/      # CI on macos-latest: test, bundle, upload artifact, publish release on tags
```

### Signing & notarization

CI ad-hoc signs by default. To ship a build that opens with **no Gatekeeper warning**, add these repository secrets (Settings → Secrets and variables → Actions) and push a `v*` tag:

| Secret | Value |
| --- | --- |
| `MACOS_CERT_P12_BASE64` | Your *Developer ID Application* certificate + key exported as .p12, base64-encoded (`base64 -i cert.p12 \| pbcopy`) |
| `MACOS_CERT_PASSWORD` | The .p12 export password |
| `APPLE_ID` | Your Apple ID email |
| `APPLE_TEAM_ID` | Your 10-character Team ID |
| `APPLE_APP_PASSWORD` | An [app-specific password](https://support.apple.com/102654) for that Apple ID |

The workflow then signs with the hardened runtime, notarizes the app and DMG with `notarytool`, and staples the tickets.
## Tech stack

Swift 5.9 · SwiftUI `MenuBarExtra` (menu bar–only, `LSUIElement`) · ServiceManagement (`SMAppService` login item) · CoreWLAN · CoreLocation · Security/Keychain · URLSession async/await · Swift Package Manager · XCTest · GitHub Actions (macOS runners, universal binary, ad-hoc codesign, automated releases).

## Limitations

- Only networks you've joined before (saved credentials) are tested; open/unknown networks are skipped.
- Enterprise (802.1X) networks may not be joinable programmatically.
- Captive-portal networks (hotels, cafés) will report "couldn't reach the internet" until you log in through the portal.
- Results reflect a single moment in time; Wi-Fi speeds fluctuate.

## Contributing

Issues and pull requests are welcome. Please run `swift test` before opening a PR.

## License

[MIT](LICENSE) © Mrinal Deb
