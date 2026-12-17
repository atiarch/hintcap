import Foundation

/// How often the user does something by clicking and by keyboard, so that the most useful tips come first
/// and the ones they already use go away by themselves.
///
/// Holds only identifiers of tips, shortcuts and apps. Old habits fade: a count halves every two weeks.
public struct Habits: Codable, Equatable, Sendable {
    private struct Count: Codable, Equatable, Sendable {
        var value = 0.0
        var updated = Date.distantPast
        /// On how many different days it happened.
        var days = 0

        func value(at now: Date) -> Double { value * pow(0.5, max(now.timeIntervalSince(updated), 0) / Habits.halfLife) }
        mutating func add(at now: Date) {
            let isNewDay = !Calendar.current.isDate(now, inSameDayAs: updated)
            self = Count(value: value(at: now) + 1, updated: now, days: days + (isNewDay ? 1 : 0))
        }
    }

    private static let halfLife: TimeInterval = 14 * 24 * 60 * 60
    private static let frequent = 2.5
    private static let mastered = 4.5
    private static let daysToMaster = 3
    private static let maxEntries = 300
    private static let separator: Character = "|"

    private var clicks: [String: Count] = [:]
    private var keyboard: [String: Count] = [:]

    public init() {}

    /// - Parameter app: The app's bundle identifier, for commands that only mean something there.
    public mutating func recordClick(_ tip: String, in app: String? = nil, now: Date = .now) {
        Self.add(app.map { $0 + String(Self.separator) + tip } ?? tip, to: &clicks, now: now)
    }

    public mutating func recordKeyboard(_ tip: String, now: Date = .now) { Self.add(tip, to: &keyboard, now: now) }

    private static func add(_ key: String, to counts: inout [String: Count], now: Date) {
        counts[key, default: Count()].add(at: now)
        guard counts.count > maxEntries, let rarest = counts.filter({ $0.key != key }).min(by: { $0.value.value(at: now) < $1.value.value(at: now) })
        else { return }
        counts[rarest.key] = nil
    }

    /// Built-in tips the user keeps doing the slow way, and how often.
    public func frequentClicks(now: Date = .now) -> [String: Double] {
        clicks.filter { !$0.key.contains(Self.separator) }.mapValues { $0.value(at: now) }.filter { $0.value >= Self.frequent }
    }

    /// Menu commands the user keeps clicking in an app, the most frequent first.
    public func frequentCommands(in app: String, now: Date = .now) -> [String] {
        let prefix = app + String(Self.separator)
        return clicks.filter { $0.key.hasPrefix(prefix) && $0.value.value(at: now) >= Self.frequent }
            .sorted { ($1.value.value(at: now), $0.key) < ($0.value.value(at: now), $1.key) }
            .map { String($0.key.dropFirst(prefix.count)) }
    }

    /// Tips the user has been doing by keyboard on several days, and hardly ever by clicking.
    /// Many times in one hour is trying something out, not knowing it.
    public func mastered(now: Date = .now) -> Set<String> {
        Set(keyboard.filter { tip, count in
            let uses = count.value(at: now)
            return count.days >= Self.daysToMaster && uses >= Self.mastered && uses >= 4 * (clicks[tip]?.value(at: now) ?? 0)
        }.keys)
    }

    /// Starts over with tips the user wants to learn again.
    public mutating func forgetKeyboard(_ tips: Set<String>) { tips.forEach { keyboard[$0] = nil } }
}
