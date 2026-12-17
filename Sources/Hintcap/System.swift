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
        return time(since: anyInput)
    }

    /// How long before now the keyboard and the mouse were used. Says nothing about which key it was.
    ///
    /// The answer comes a moment later, because macOS updates these times only every half second.
    static func keyboardUse() async -> KeyboardUse {
        let start = ContinuousClock.now
        try? await Task.sleep(for: .milliseconds(700))
        let delay = (ContinuousClock.now - start) / .seconds(1)
        return KeyboardUse(
            sinceClick: time(since: .leftMouseDown) - delay, sinceKey: time(since: .keyDown) - delay,
            sinceModifier: time(since: .flagsChanged) - delay)
    }

    private static func time(since type: CGEventType) -> TimeInterval {
        CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: type)
    }
}

extension TrackpadSettings {
    /// Whether content follows the fingers. Without it, the swipe between pages goes the other way.
    static var isScrollingNatural: Bool { UserDefaults.standard.object(forKey: "com.apple.swipescrolldirection") as? Bool ?? true }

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
