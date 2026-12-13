import SwiftUI

@main
struct WiFiSpeedScoutApp: App {
    @StateObject private var model = ScoutViewModel()

    var body: some Scene {
        Window("Wi-Fi Speed Scout", id: "main") {
            ContentView(model: model)
        }
        .defaultSize(width: 520, height: 480)

        MenuBarExtra("Wi-Fi Speed Scout", systemImage: "wifi") {
            ContentView(model: model)
                .frame(width: 460, height: 440)
        }
        .menuBarExtraStyle(.window)
    }
}
