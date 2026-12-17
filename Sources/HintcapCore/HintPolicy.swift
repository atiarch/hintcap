import Foundation

/// Keeps click hints helpful instead of nagging.
public struct HintPolicy {
    public static let menuPrefix = "menu:"
    static let minimumGap: TimeInterval = 3
    public static let repeatGap: TimeInterval = 20
    /// Mission Control is opened far more often than any one button is clicked, and not always to switch apps.
    public static let missionControlGap: TimeInterval = 10 * 60
    /// Apps have countless menu commands and no "learned" switch for them, so each one retires by itself.
    static let maxMenuHints = 8

    private var lastShown: [String: Date] = [:]
    private var lastAny = Date.distantPast

    public init() {}

    /// Returns true, and remembers it, if the tip may be shown now.
    public mutating func shouldShow(_ tip: Tip, learned: Set<String>, timesShown: Int = 0, repeatGap: TimeInterval = HintPolicy.repeatGap, now: Date = .now) -> Bool {
        guard !learned.contains(tip.id),
              now.timeIntervalSince(lastAny) >= Self.minimumGap,
              now.timeIntervalSince(lastShown[tip.id] ?? .distantPast) >= repeatGap,
              !Self.isCounted(tip) || timesShown < Self.maxMenuHints
        else { return false }
        lastShown[tip.id] = now
        lastAny = now
        return true
    }

    public static func isCounted(_ tip: Tip) -> Bool { tip.id.hasPrefix(menuPrefix) }
}
