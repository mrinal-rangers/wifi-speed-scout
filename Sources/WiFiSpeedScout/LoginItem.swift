import Foundation
import ServiceManagement

/// Keeps WiFi Speed Scout in the menu bar permanently by launching it at login.
@MainActor
final class LoginItem: ObservableObject {
    @Published private(set) var isEnabled = SMAppService.mainApp.status == .enabled

    /// Turns "Open at login" on the very first time the app runs; afterwards the user's choice is kept.
    nonisolated static func enableOnFirstLaunch() {
        let key = "didRegisterLoginItem"
        guard !UserDefaults.standard.bool(forKey: key) else { return }
        UserDefaults.standard.set(true, forKey: key)
        do {
            try SMAppService.mainApp.register()
        } catch {
            NSLog("WiFi Speed Scout: could not add login item: \(error.localizedDescription)")
        }
    }

    func refresh() {
        isEnabled = SMAppService.mainApp.status == .enabled
    }

    func set(_ enabled: Bool) {
        do {
            if enabled { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
        } catch {
            NSLog("WiFi Speed Scout: login item update failed: \(error.localizedDescription)")
        }
        refresh()
    }
}