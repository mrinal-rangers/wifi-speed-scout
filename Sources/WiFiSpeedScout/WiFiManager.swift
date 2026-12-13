import CoreWLAN
import Foundation
import WiFiSpeedScoutCore

enum WiFiError: LocalizedError {
    case noInterface
    case networkNotInRange(String)
    case noInternet(String)
    case joinFailed(String, String)

    var errorDescription: String? {
        switch self {
        case .noInterface: return "No Wi-Fi interface found."
        case .networkNotInRange(let ssid): return "\(ssid) is no longer in range."
        case .noInternet(let ssid): return "Joined \(ssid) but couldn't reach the internet (captive portal?)."
        case .joinFailed(let ssid, let reason): return "Couldn't join \(ssid): \(reason)"
        }
    }
}

/// Thin wrapper around CoreWLAN. All methods may block and should be called off the main thread.
final class WiFiManager: @unchecked Sendable {
    private let client = CWWiFiClient.shared()

    private var interface: CWInterface? { client.interface() }

    var interfaceName: String { interface?.interfaceName ?? "en0" }

    var currentSSID: String? { interface?.ssid() }

    func scan() throws -> [CWNetwork] {
        guard let iface = interface else { throw WiFiError.noInterface }
        return Array(try iface.scanForNetworks(withName: nil))
    }

    /// SSIDs with saved credentials. Combines the CoreWLAN profile list with `networksetup`,
    /// since newer macOS versions may hide profile SSIDs from CoreWLAN.
    func savedSSIDs() -> Set<String> {
        var result = Set<String>()
        if let profiles = interface?.configuration()?.networkProfiles {
            for case let profile as CWNetworkProfile in profiles.array {
                if let ssid = profile.ssid, !ssid.isEmpty { result.insert(ssid) }
            }
        }
        result.formUnion(NetworkCatalog.parsePreferredNetworks(run("/usr/sbin/networksetup", ["-listpreferredwirelessnetworks", interfaceName])))
        return result
    }

    /// Reads a saved Wi-Fi password. macOS shows its own keychain authorization dialog for this.
    func keychainPassword(for ssid: String) -> String? {
        guard let ssidData = ssid.data(using: .utf8) else { return nil }
        for domain in [CWKeychainDomain.system, CWKeychainDomain.user] {
            var password: NSString?
            if CWKeychainFindWiFiPassword(domain, ssidData, &password) == errSecSuccess, let password {
                return password as String
            }
        }
        return nil
    }

    func join(_ network: CWNetwork, password: String?) throws {
        guard let iface = interface else { throw WiFiError.noInterface }
        do {
            try iface.associate(to: network, password: password)
        } catch {
            throw WiFiError.joinFailed(network.ssid ?? "network", error.localizedDescription)
        }
    }

    private func run(_ path: String, _ arguments: [String]) -> String {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: path)
        process.arguments = arguments
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = Pipe()
        do {
            try process.run()
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            process.waitUntilExit()
            return String(data: data, encoding: .utf8) ?? ""
        } catch {
            return ""
        }
    }
}

extension CWNetwork {
    var bandDescription: String {
        guard let channel = wlanChannel else { return "" }
        switch channel.channelBand {
        case .band2GHz: return "2.4 GHz"
        case .band5GHz: return "5 GHz"
        case .bandUnknown: return ""
        default: return "6 GHz"
        }
    }

    var isSecured: Bool { !supportsSecurity(.none) }
}
