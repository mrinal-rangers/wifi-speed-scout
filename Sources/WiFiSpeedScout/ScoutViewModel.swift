import CoreWLAN
import Foundation
import WiFiSpeedScoutCore

struct NetworkRow: Identifiable, Equatable {
    var id: String { network.ssid }
    var network: ScannedNetwork
    var isCurrent: Bool
    var state: TestState = .idle
    var testedAt: Date?
}

@MainActor
final class ScoutViewModel: ObservableObject {
    @Published private(set) var rows: [NetworkRow] = []
    @Published private(set) var isScanning = false
    @Published private(set) var isTesting = false
    @Published private(set) var statusMessage: String?
    @Published private(set) var errorMessage: String?

    let location = LocationPermission()
    private let wifi = WiFiManager()
    private var networksBySSID: [String: CWNetwork] = [:]
    private var passwordCache: [String: String] = [:]
    private var testTask: Task<Void, Never>?
    private var didAppear = false

    var fastestSSID: String? {
        rows.compactMap { row in row.state.result.map { (row.id, $0.downloadMbps) } }
            .max { $0.1 < $1.1 }?.0
    }

    func onAppear() async {
        guard !didAppear else { return }
        didAppear = true
        if location.status == .notDetermined { location.request() }
        await refresh()
    }

    func refresh() async {
        guard !isScanning, !isTesting else { return }
        isScanning = true
        errorMessage = nil
        defer { isScanning = false }

        let wifi = self.wifi
        do {
            let (networks, saved, current) = try await Task.detached {
                (try wifi.scan(), wifi.savedSSIDs(), wifi.currentSSID)
            }.value

            var bySSID: [String: CWNetwork] = [:]
            var scanned: [ScannedNetwork] = []
            for network in networks {
                guard let ssid = network.ssid, !ssid.isEmpty else { continue }
                if (bySSID[ssid]?.rssiValue ?? Int.min) < network.rssiValue { bySSID[ssid] = network }
                scanned.append(ScannedNetwork(ssid: ssid, rssi: network.rssiValue, band: network.bandDescription, isSecure: network.isSecured))
            }
            networksBySSID = bySSID

            let previous = Dictionary(uniqueKeysWithValues: rows.map { ($0.id, $0) })
            rows = NetworkCatalog.knownNetworks(scanned: scanned, savedSSIDs: saved, currentSSID: current).map { network in
                var row = NetworkRow(network: network, isCurrent: network.ssid == current)
                if let old = previous[network.ssid] {
                    row.state = old.state
                    row.testedAt = old.testedAt
                }
                return row
            }
            if rows.isEmpty, !location.isAuthorized {
                errorMessage = "Allow Location access so macOS reveals nearby Wi-Fi names."
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func testAll() { start(rows.map(\.id)) }

    func test(_ ssid: String) { start([ssid]) }

    func cancel() {
        testTask?.cancel()
        statusMessage = "Stopping…"
    }

    private func start(_ ssids: [String]) {
        guard !isTesting, !ssids.isEmpty else { return }
        isTesting = true
        for ssid in ssids { update(ssid) { $0.state = .queued } }
        testTask = Task { [weak self] in
            await self?.runTests(ssids)
        }
    }

    private func runTests(_ ssids: [String]) async {
        let wifi = self.wifi
        let original = await Task.detached { wifi.currentSSID }.value
        // Test the network we're already on first so we don't switch away and back unnecessarily.
        let ordered = ssids.filter { $0 == original } + ssids.filter { $0 != original }

        for ssid in ordered {
            if Task.isCancelled {
                update(ssid) { if $0.state == .queued { $0.state = .idle } }
                continue
            }
            await testOne(ssid)
        }

        if let original {
            let now = await Task.detached { wifi.currentSSID }.value
            if now != original {
                statusMessage = "Reconnecting to \(original)…"
                do {
                    try await join(original, allowPrompt: false)
                } catch {
                    errorMessage = "Couldn't reconnect to \(original). Pick it from the Wi-Fi menu."
                }
            }
        }

        statusMessage = nil
        isTesting = false
        testTask = nil
        for index in rows.indices { rows[index].isCurrent = rows[index].id == original }
    }

    private func testOne(_ ssid: String) async {
        let wifi = self.wifi
        do {
            let current = await Task.detached { wifi.currentSSID }.value
            if current != ssid {
                update(ssid) { $0.state = .connecting }
                statusMessage = "Joining \(ssid)…"
                try await join(ssid, allowPrompt: true)
            }
            statusMessage = "Testing \(ssid)…"
            update(ssid) { $0.state = .measuring("Waiting for internet") }
            let tester = SpeedTester()
            guard await tester.waitForInternet(timeout: 25) else {
                try Task.checkCancellation()
                throw WiFiError.noInternet(ssid)
            }
            let result = try await tester.run { phase in
                Task { @MainActor [weak self] in
                    self?.update(ssid) { row in
                        if row.state.isInProgress { row.state = .measuring(phase) }
                    }
                }
            }
            update(ssid) {
                $0.state = .done(result)
                $0.testedAt = Date()
            }
        } catch {
            if Task.isCancelled {
                update(ssid) { $0.state = .idle }
            } else {
                update(ssid) { $0.state = .failed(error.localizedDescription) }
            }
        }
    }

    private func join(_ ssid: String, allowPrompt: Bool) async throws {
        guard let network = networksBySSID[ssid] else { throw WiFiError.networkNotInRange(ssid) }
        let wifi = self.wifi
        let secured = network.isSecured

        var password = passwordCache[ssid]
        if password == nil, secured {
            password = await Task.detached { wifi.keychainPassword(for: ssid) }.value
        }

        do {
            let attempt = password
            try await Task.detached { try wifi.join(network, password: attempt) }.value
        } catch {
            guard secured, allowPrompt, !Task.isCancelled, let typed = PasswordPrompt.ask(ssid: ssid) else { throw error }
            try await Task.detached { try wifi.join(network, password: typed) }.value
            password = typed
        }
        if let password { passwordCache[ssid] = password }
    }

    private func update(_ ssid: String, _ change: (inout NetworkRow) -> Void) {
        guard let index = rows.firstIndex(where: { $0.id == ssid }) else { return }
        change(&rows[index])
    }
}
