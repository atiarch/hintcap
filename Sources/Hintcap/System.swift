import AppKit
import os

nonisolated let log = Logger(subsystem: Bundle.main.bundleIdentifier ?? "Hintcap", category: "hints")

/// Looks a key up in Localizable.strings. macOS picks the language; English is the fallback.
func localized(_ key: String) -> String { Bundle.main.localizedString(forKey: key, value: nil, table: nil) }

enum UserActivity {
    /// Seconds since the last input of any kind.
    static var idleTime: TimeInterval {
        guard let anyInput = CGEventType(rawValue: ~0) else { return 0 }
        return CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: anyInput)
    }
}

enum SystemShortcuts {
    /// The character macOS uses with ⌘ to cycle an app's windows. Depends on the keyboard layout.
    static var windowCycleKey: String {
        let moveFocusToNextWindow = "27"
        guard let all = UserDefaults(suiteName: "com.apple.symbolichotkeys")?.dictionary(forKey: "AppleSymbolicHotKeys"),
              let entry = all[moveFocusToNextWindow] as? [String: Any],
              let value = entry["value"] as? [String: Any],
              let code = (value["parameters"] as? [Int])?.first,
              code != 0xFFFF, let scalar = Unicode.Scalar(code)
        else { return "`" }
        return String(scalar)
    }
}
