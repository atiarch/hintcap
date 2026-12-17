import AppKit
import ServiceManagement

/// The accessibility permission, which lets Hintcap see what was clicked. Only the user can grant it.
enum ClickAccess {
    static var isGranted: Bool { AXIsProcessTrusted() }

    /// Set on the system-wide element, this applies to every request. On an app's element it would not
    /// apply to the app's menus and buttons, and a frozen app could block each request for seconds.
    static func limitWaiting() { AXUIElementSetMessagingTimeout(AXUIElementCreateSystemWide(), 0.3) }

    /// Posted by macOS when the list of permitted apps changes.
    static let didChange = Notification.Name("com.apple.accessibility.api")

    static func request() {
        if !isGranted {
            let prompt = "AXTrustedCheckOptionPrompt"   // kAXTrustedCheckOptionPrompt is not concurrency-safe
            _ = AXIsProcessTrustedWithOptions([prompt: true] as CFDictionary)
        }
        if let pane = URL(string: "x-apple.systempreferences:com.apple.settings.PrivacySecurity.extension?Privacy_Accessibility") {
            NSWorkspace.shared.open(pane)
        }
    }
}

enum LoginItem {
    static var isEnabled: Bool { SMAppService.mainApp.status == .enabled }

    static func setEnabled(_ enabled: Bool) {
        do {
            if enabled { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
        } catch {
            NSAlert(error: error).runModal()
        }
    }
}
