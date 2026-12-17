import Foundation

/// Keeps hints helpful instead of nagging.
public struct HintPolicy {
    /// What brought a hint up.
    public enum Trigger: Sendable {
        case click, hover, missionControl

        /// How long the same tip stays away afterwards.
        var repeatGap: TimeInterval {
            switch self {
            case .click: 20
            // The pointer also rests on things without any intent to click them, and Mission Control
            // is opened far more often than any one button is clicked, not always to switch apps.
            case .hover, .missionControl: 10 * 60
            }
        }
    }

    /// macOS opens its own panel when the pointer rests on the full-screen button.
    private static let notOnHover: Set = ["fullScreen"]
    public static let menuPrefix = "menu:"
    static let minimumGap: TimeInterval = 3

    private var lastShown: [String: Date] = [:]
    private var lastAny = Date.distantPast

    public init() {}

    /// Returns true, and remembers it, if the tip may be shown now.
    public mutating func shouldShow(
        _ tip: Tip, for trigger: Trigger, learned: Set<String>, timesShown: Int = 0, frequency: HintFrequency = .normal, now: Date = .now
    ) -> Bool {
        guard !learned.contains(tip.id), trigger != .hover || !Self.notOnHover.contains(tip.id),
              now.timeIntervalSince(lastAny) >= Self.minimumGap,
              now.timeIntervalSince(lastShown[tip.id] ?? .distantPast) >= trigger.repeatGap * frequency.gapFactor,
              !Self.isCounted(tip) || timesShown < frequency.maxMenuHints
        else { return false }
        lastShown[tip.id] = now
        // A click says more than a resting pointer, so it needn't wait for one.
        if trigger != .hover { lastAny = now }
        return true
    }

    public static func isCounted(_ tip: Tip) -> Bool { tip.id.hasPrefix(menuPrefix) }
}
