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

    public static let menuPrefix = "menu:"
    /// A card that a click brought up can be read before a resting pointer replaces it.
    static let readingTime: TimeInterval = 1.5

    private var lastShown: [String: Date] = [:]
    private var lastAny = Date.distantPast

    public init() {}

    /// Returns true, and remembers it, if the tip may be shown now.
    public mutating func shouldShow(
        _ tip: Tip, for trigger: Trigger, learned: Set<String>, timesShown: Int = 0, frequency: HintFrequency = .normal, now: Date = .now
    ) -> Bool {
        guard !learned.contains(tip.id),
              trigger != .hover || now.timeIntervalSince(lastAny) >= Self.readingTime,
              now.timeIntervalSince(lastShown[tip.id] ?? .distantPast) >= trigger.repeatGap * frequency.gapFactor,
              !Self.isCounted(tip) || timesShown < frequency.maxMenuHints
        else { return false }
        lastShown[tip.id] = now
        // A click says more than a resting pointer, so its card replaces any other at once.
        if trigger != .hover { lastAny = now }
        return true
    }

    public static func isCounted(_ tip: Tip) -> Bool { tip.id.hasPrefix(menuPrefix) }
}
