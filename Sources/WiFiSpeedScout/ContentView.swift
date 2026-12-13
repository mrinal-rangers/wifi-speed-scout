import AppKit
import SwiftUI
import WiFiSpeedScoutCore

struct ContentView: View {
    @ObservedObject var model: ScoutViewModel
    @ObservedObject var loginItem: LoginItem

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider()
            LocationBanner(location: model.location) {
                Task { await model.refresh() }
            }
            if let error = model.errorMessage {
                Label(error, systemImage: "exclamationmark.triangle.fill")
                    .font(.callout)
                    .foregroundStyle(.orange)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
            }
            content
            Divider()
            footer
        }
        .frame(minWidth: 460, minHeight: 380)
        .task {
            loginItem.refresh()
            await model.onAppear()
        }
    }

    private var header: some View {
        HStack(spacing: 10) {
            Image(systemName: "wifi.circle.fill")
                .font(.system(size: 26))
                .foregroundStyle(.tint)
            VStack(alignment: .leading, spacing: 1) {
                Text("WiFi Speed Scout").font(.headline)
                Text("Saved networks in range").font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            Button {
                Task { await model.refresh() }
            } label: {
                if model.isScanning {
                    ProgressView().controlSize(.small)
                } else {
                    Image(systemName: "arrow.clockwise")
                }
            }
            .help("Rescan networks")
            .disabled(model.isScanning || model.isTesting)

            if model.isTesting {
                Button("Stop", role: .cancel) { model.cancel() }
            } else {
                Button("Test All") { model.testAll() }
                    .keyboardShortcut(.defaultAction)
                    .disabled(model.rows.isEmpty || model.isScanning)
            }
        }
        .padding(14)
    }

    @ViewBuilder
    private var content: some View {
        if model.rows.isEmpty {
            VStack(spacing: 10) {
                Spacer()
                if model.isScanning {
                    ProgressView("Scanning for networks…")
                } else {
                    Image(systemName: "wifi.exclamationmark").font(.system(size: 34)).foregroundStyle(.secondary)
                    Text("No saved networks in range").font(.headline)
                    Text("Networks you've joined before will show up here when they're nearby.")
                        .font(.callout).foregroundStyle(.secondary).multilineTextAlignment(.center)
                }
                Spacer()
            }
            .padding()
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            List(model.rows) { row in
                NetworkRowView(
                    row: row,
                    isFastest: row.id == model.fastestSSID && model.rows.filter { $0.state.result != nil }.count > 1,
                    canTest: !model.isTesting
                ) {
                    model.test(row.id)
                }
            }
            .listStyle(.inset)
        }
    }

    private var footer: some View {
        HStack {
            if let status = model.statusMessage {
                ProgressView().controlSize(.small)
                Text(status)
            } else {
                Text("Wi-Fi switches briefly while testing.")
            }
            Spacer()
            Toggle("Open at login", isOn: Binding(get: { loginItem.isEnabled }, set: { loginItem.set($0) }))
                .toggleStyle(.checkbox)
                .help("Keep the WiFi Speed Scout icon in the menu bar after you restart your Mac")
            Button("Quit") { NSApp.terminate(nil) }
                .buttonStyle(.borderless)
                .keyboardShortcut("q")
        }
        .foregroundStyle(.secondary)
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
    }
}

struct NetworkRowView: View {
    let row: NetworkRow
    let isFastest: Bool
    let canTest: Bool
    let onTest: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "wifi", variableValue: row.network.signalStrength)
                .font(.title3)
                .frame(width: 26)
                .foregroundStyle(row.isCurrent ? Color.accentColor : .primary)

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(row.network.ssid).font(.body.weight(.medium)).lineLimit(1)
                    if row.network.isSecure {
                        Image(systemName: "lock.fill").font(.caption2).foregroundStyle(.secondary)
                    }
                    if row.isCurrent { Badge(text: "Connected", color: .accentColor) }
                    if isFastest { Badge(text: "Fastest", color: .green) }
                }
                Text([row.network.band, "\(row.network.rssi) dBm"].filter { !$0.isEmpty }.joined(separator: " · "))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer(minLength: 8)
            trailing
        }
        .padding(.vertical, 4)
    }

    @ViewBuilder
    private var trailing: some View {
        switch row.state {
        case .idle:
            Button("Test", action: onTest).disabled(!canTest)
        case .queued:
            Label("Queued", systemImage: "clock").font(.caption).foregroundStyle(.secondary)
        case .connecting:
            Loader(text: "Joining…")
        case .measuring(let phase):
            Loader(text: phase)
        case .done(let result):
            HStack(spacing: 10) {
                ResultView(result: result)
                Button(action: onTest) { Image(systemName: "arrow.clockwise") }
                    .buttonStyle(.borderless)
                    .help("Test again")
                    .disabled(!canTest)
            }
        case .failed(let message):
            HStack(spacing: 8) {
                Label("Failed", systemImage: "exclamationmark.triangle.fill")
                    .font(.caption)
                    .foregroundStyle(.orange)
                    .help(message)
                Button("Retry", action: onTest).disabled(!canTest)
            }
        }
    }
}

private struct Loader: View {
    let text: String

    var body: some View {
        HStack(spacing: 6) {
            ProgressView().controlSize(.small)
            Text(text).font(.caption).foregroundStyle(.secondary)
        }
    }
}

private struct ResultView: View {
    let result: SpeedResult

    var body: some View {
        VStack(alignment: .trailing, spacing: 2) {
            HStack(spacing: 8) {
                Label(format(result.downloadMbps), systemImage: "arrow.down")
                Label(format(result.uploadMbps), systemImage: "arrow.up")
            }
            .font(.callout.monospacedDigit().weight(.semibold))
            Text("\(Int(result.latencyMs.rounded())) ms ping")
                .font(.caption.monospacedDigit())
                .foregroundStyle(.secondary)
        }
        .labelStyle(.titleAndIcon)
    }

    private func format(_ mbps: Double) -> String {
        mbps >= 100 ? "\(Int(mbps.rounded())) Mbps" : String(format: "%.1f Mbps", mbps)
    }
}

private struct Badge: View {
    let text: String
    let color: Color

    var body: some View {
        Text(text)
            .font(.caption2.weight(.semibold))
            .padding(.horizontal, 6)
            .padding(.vertical, 1)
            .background(color.opacity(0.18), in: Capsule())
            .foregroundStyle(color)
    }
}

private struct LocationBanner: View {
    @ObservedObject var location: LocationPermission
    let onAuthorized: () -> Void

    var body: some View {
        Group {
            if !location.isAuthorized {
                HStack(alignment: .top, spacing: 10) {
                    Image(systemName: "location.slash.fill").foregroundStyle(.orange)
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Location access needed").font(.callout.weight(.semibold))
                        Text("macOS only shares Wi-Fi network names with apps that have Location Services permission. Your location is never used or stored.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer()
                    if location.isDenied {
                        Button("Open Settings") {
                            if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_LocationServices") {
                                NSWorkspace.shared.open(url)
                            }
                        }
                    } else {
                        Button("Allow") { location.request() }
                    }
                }
                .padding(12)
                .background(Color.orange.opacity(0.08))
            }
        }
        .onChange(of: location.isAuthorized) { authorized in
            if authorized { onAuthorized() }
        }
    }
}
