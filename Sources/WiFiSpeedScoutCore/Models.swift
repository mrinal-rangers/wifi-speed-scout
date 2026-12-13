import Foundation

/// Result of a single speed test run.
public struct SpeedResult: Equatable, Sendable {
    public var downloadMbps: Double
    public var uploadMbps: Double
    public var latencyMs: Double

    public init(downloadMbps: Double, uploadMbps: Double, latencyMs: Double) {
        self.downloadMbps = downloadMbps
        self.uploadMbps = uploadMbps
        self.latencyMs = latencyMs
    }
}

/// Lifecycle of a per-network test, used to drive the row loader in the UI.
public enum TestState: Equatable, Sendable {
    case idle
    case queued
    case connecting
    case measuring(String)
    case done(SpeedResult)
    case failed(String)

    public var isInProgress: Bool {
        switch self {
        case .queued, .connecting, .measuring: return true
        default: return false
        }
    }

    public var result: SpeedResult? {
        if case .done(let r) = self { return r }
        return nil
    }
}

/// Plain description of a network seen in a Wi-Fi scan.
public struct ScannedNetwork: Hashable, Sendable {
    public var ssid: String
    public var rssi: Int
    public var band: String
    public var isSecure: Bool

    public init(ssid: String, rssi: Int, band: String, isSecure: Bool) {
        self.ssid = ssid
        self.rssi = rssi
        self.band = band
        self.isSecure = isSecure
    }

    /// Signal strength mapped to 0...1 (-90 dBm → 0, -30 dBm → 1).
    public var signalStrength: Double {
        min(1, max(0, Double(rssi + 90) / 60))
    }
}

public enum NetworkCatalog {
    /// Keeps only networks that are in range *and* have saved credentials (or are the current network),
    /// de-duplicated by SSID (strongest BSSID wins), sorted with the current network first, then by signal.
    public static func knownNetworks(
        scanned: [ScannedNetwork],
        savedSSIDs: Set<String>,
        currentSSID: String?
    ) -> [ScannedNetwork] {
        var best: [String: ScannedNetwork] = [:]
        for network in scanned where !network.ssid.isEmpty {
            guard savedSSIDs.contains(network.ssid) || network.ssid == currentSSID else { continue }
            if let existing = best[network.ssid], existing.rssi >= network.rssi { continue }
            best[network.ssid] = network
        }
        return best.values.sorted { a, b in
            if (a.ssid == currentSSID) != (b.ssid == currentSSID) { return a.ssid == currentSSID }
            if a.rssi != b.rssi { return a.rssi > b.rssi }
            return a.ssid.localizedCaseInsensitiveCompare(b.ssid) == .orderedAscending
        }
    }

    /// Parses the output of `networksetup -listpreferredwirelessnetworks <iface>`.
    public static func parsePreferredNetworks(_ output: String) -> Set<String> {
        var result = Set<String>()
        for line in output.split(separator: "\n", omittingEmptySubsequences: true) {
            guard line.hasPrefix("\t") || line.hasPrefix(" ") else { continue }
            let ssid = line.trimmingCharacters(in: .whitespaces)
            if !ssid.isEmpty { result.insert(ssid) }
        }
        return result
    }
}
