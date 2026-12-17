import AppKit
import HintcapCore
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

extension TrackpadSettings {
    /// The settings as they are right now.
    static var current: TrackpadSettings {
        func reader(_ domain: String) -> Reader {
            let defaults = UserDefaults(suiteName: domain)
            return { (defaults?.object(forKey: $0) as? NSNumber)?.intValue }
        }
        return TrackpadSettings(
            trackpad: reader("com.apple.AppleMultitouchTrackpad"),
            dock: reader("com.apple.dock"),
            global: { (UserDefaults.standard.object(forKey: $0) as? NSNumber)?.intValue })
    }
}
