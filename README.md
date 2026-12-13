# Wi-Fi Speed Scout

**See how fast each of your saved Wi-Fi networks really is — before you commit to one.**

Wi-Fi Speed Scout is a small, open-source macOS app (window + menu bar) that finds every nearby Wi-Fi network you already have a password for, briefly joins each one, measures its real internet speed, and then puts you back on the network you started on. Each network shows a loader while it is being tested, followed by download / upload / ping results, and the fastest one gets a **Fastest** badge.

[![Build](https://github.com/mrinal-rangers/wifi-speed-scout/actions/workflows/build.yml/badge.svg)](https://github.com/mrinal-rangers/wifi-speed-scout/actions/workflows/build.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)
![macOS 13+](https://img.shields.io/badge/macOS-13%2B-lightgrey)

```
┌──────────────────────────────────────────────────────────────┐
│ ◉ Wi-Fi Speed Scout                         ⟳   [ Test All ] │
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

➡️ **[Download the latest release (WiFiSpeedScout-macOS.zip)](https://github.com/mrinal-rangers/wifi-speed-scout/releases/latest/download/WiFiSpeedScout-macOS.zip)** — universal binary (Apple silicon + Intel), macOS 13 Ventura or later.

Builds from every commit are also available as artifacts on the [Actions tab](https://github.com/mrinal-rangers/wifi-speed-scout/actions/workflows/build.yml).

## Install

### Quickest: one-line install (recommended)

Paste this into **Terminal**:

```bash
curl -fsSL https://raw.githubusercontent.com/mrinal-rangers/wifi-speed-scout/main/scripts/install.sh | bash
```

It downloads the latest release into `/Applications` and opens it. Files downloaded with `curl` aren't quarantined, so macOS won't block the app ([see the script](scripts/install.sh)).

### Manual install

1. Download and unzip `WiFiSpeedScout-macOS.zip`.
2. Drag **Wi-Fi Speed Scout.app** into `/Applications`.
3. The app is open source and ad-hoc signed but **not notarized by Apple** (notarization requires a paid Apple Developer account). The first time you open it, macOS shows **"Wi-Fi Speed Scout" Not Opened: Apple could not verify…**. Click **Done** (not *Move to Bin*), then allow it:
   - **macOS 15 Sequoia and later:** open **System Settings → Privacy & Security**, scroll down to *"Wi-Fi Speed Scout" was blocked…*, click **Open Anyway**, and confirm with your password. (Right-click → Open no longer works around this on Sequoia.)
   - **macOS 13–14:** right-click the app → **Open** → **Open**.
   - **Any version, from Terminal:** `xattr -dr com.apple.quarantine "/Applications/Wi-Fi Speed Scout.app"`
4. Launch it. You'll find it both as a window and as a Wi-Fi icon in the menu bar.

## How it works

macOS cannot measure a network's internet throughput without actually being connected to it — signal strength alone says nothing about the speed of the line behind the router. So Wi-Fi Speed Scout does the honest thing:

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
bash scripts/bundle.sh 1.0.0  # builds dist/Wi-Fi Speed Scout.app and a zip
open "dist/Wi-Fi Speed Scout.app"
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

## Tech stack

Swift 5.9 · SwiftUI (`Window` + `MenuBarExtra`) · CoreWLAN · CoreLocation · Security/Keychain · URLSession async/await · Swift Package Manager · XCTest · GitHub Actions (macOS runners, universal binary, ad-hoc codesign, automated releases).

## Limitations

- Only networks you've joined before (saved credentials) are tested; open/unknown networks are skipped.
- Enterprise (802.1X) networks may not be joinable programmatically.
- Captive-portal networks (hotels, cafés) will report "couldn't reach the internet" until you log in through the portal.
- Results reflect a single moment in time; Wi-Fi speeds fluctuate.

## Contributing

Issues and pull requests are welcome. Please run `swift test` before opening a PR.

## License

[MIT](LICENSE) © Mrinal Deb
