import AppKit

enum PasswordPrompt {
    /// Asks the user for a Wi-Fi password when the keychain one can't be read. Returns nil if skipped.
    @MainActor
    static func ask(ssid: String) -> String? {
        let alert = NSAlert()
        alert.messageText = "Password for “\(ssid)”"
        alert.informativeText = "Wi-Fi Speed Scout couldn't use the saved password for this network. Enter it to test the network. It is only kept in memory while the app runs."
        alert.addButton(withTitle: "Join & Test")
        alert.addButton(withTitle: "Skip")
        let field = NSSecureTextField(frame: NSRect(x: 0, y: 0, width: 260, height: 24))
        field.placeholderString = "Wi-Fi password"
        alert.accessoryView = field
        alert.window.initialFirstResponder = field
        NSApp.activate(ignoringOtherApps: true)
        guard alert.runModal() == .alertFirstButtonReturn, !field.stringValue.isEmpty else { return nil }
        return field.stringValue
    }
}
