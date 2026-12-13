import AppKit
import SwiftUI

@main
struct WiFiSpeedScoutApp: App {
    @NSApplicationDelegateAdaptor private var appDelegate: AppDelegate
    @StateObject private var model = ScoutViewModel()
    @StateObject private var loginItem = LoginItem()

    var body: some Scene {
        MenuBarExtra {
            ContentView(model: model, loginItem: loginItem)
                .frame(width: 460, height: 460)
        } label: {
            Image(systemName: model.isTesting ? "arrow.down.circle" : "speedometer")
        }
        .menuBarExtraStyle(.window)
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        LoginItem.enableOnFirstLaunch()
        // `--open-panel` pops the menu bar panel open on launch (used by the CI smoke test screenshot).
        guard CommandLine.arguments.contains("--open-panel") else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
            for window in NSApp.windows where window.className.contains("StatusBar") {
                if let button = Self.findButton(in: window.contentView) {
                    button.performClick(nil)
                    return
                }
            }
        }
    }

    private static func findButton(in view: NSView?) -> NSButton? {
        guard let view else { return nil }
        if let button = view as? NSButton { return button }
        for sub in view.subviews { if let found = findButton(in: sub) { return found } }
        return nil
    }
}
