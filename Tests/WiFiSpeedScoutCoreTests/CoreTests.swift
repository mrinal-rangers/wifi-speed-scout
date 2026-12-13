import XCTest
@testable import WiFiSpeedScoutCore

final class CoreTests: XCTestCase {
    func testMegabitsPerSecond() {
        XCTAssertEqual(SpeedMath.megabitsPerSecond(bytes: 12_500_000, seconds: 1), 100, accuracy: 0.0001)
        XCTAssertEqual(SpeedMath.megabitsPerSecond(bytes: 1000, seconds: 0), 0)
    }

    func testMedian() {
        XCTAssertNil(SpeedMath.median([]))
        XCTAssertEqual(SpeedMath.median([30, 10, 20]), 20)
        XCTAssertEqual(SpeedMath.median([40, 10, 20, 30]), 25)
    }

    func testKnownNetworksFiltersDedupesAndSorts() {
        let scanned = [
            ScannedNetwork(ssid: "Cafe", rssi: -80, band: "2.4 GHz", isSecure: true),
            ScannedNetwork(ssid: "Home", rssi: -70, band: "2.4 GHz", isSecure: true),
            ScannedNetwork(ssid: "Home", rssi: -50, band: "5 GHz", isSecure: true),
            ScannedNetwork(ssid: "Office", rssi: -40, band: "5 GHz", isSecure: true),
            ScannedNetwork(ssid: "Stranger", rssi: -30, band: "5 GHz", isSecure: true),
            ScannedNetwork(ssid: "", rssi: -20, band: "5 GHz", isSecure: false),
        ]
        let result = NetworkCatalog.knownNetworks(scanned: scanned, savedSSIDs: ["Home", "Office"], currentSSID: "Cafe")
        XCTAssertEqual(result.map(\.ssid), ["Cafe", "Office", "Home"])
        XCTAssertEqual(result.last?.band, "5 GHz")
    }

    func testParsePreferredNetworks() {
        let output = "Preferred networks on en0:\n\tHome Wi-Fi\n\tOffice\n"
        XCTAssertEqual(NetworkCatalog.parsePreferredNetworks(output), ["Home Wi-Fi", "Office"])
    }
}
