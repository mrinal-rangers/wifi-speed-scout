import CoreLocation
import Foundation

/// macOS only reveals Wi-Fi network names (SSIDs) to apps that have Location Services permission.
final class LocationPermission: NSObject, ObservableObject, CLLocationManagerDelegate {
    @Published private(set) var status: CLAuthorizationStatus
    private let manager = CLLocationManager()

    override init() {
        status = manager.authorizationStatus
        super.init()
        manager.delegate = self
    }

    var isAuthorized: Bool {
        switch status {
        case .notDetermined, .denied, .restricted: return false
        default: return true
        }
    }

    var isDenied: Bool { status == .denied || status == .restricted }

    func request() {
        manager.requestWhenInUseAuthorization()
        // On some macOS versions the prompt only appears once location updates are requested.
        manager.startUpdatingLocation()
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let newStatus = manager.authorizationStatus
        if newStatus != .notDetermined { manager.stopUpdatingLocation() }
        DispatchQueue.main.async { self.status = newStatus }
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        manager.stopUpdatingLocation()
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {}
}
