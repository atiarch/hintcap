import Foundation

/// How long a card is on screen, counted from when it appears.
public struct CardTiming: Equatable, Sendable {
    /// The card has come in and can be read. Then its keys light up in the order to press them.
    public static let appearing: TimeInterval = 0.24
    public static let perKey: TimeInterval = 0.13
    /// What it takes to read a card once its keys are lit.
    static let reading: TimeInterval = 1

    /// When it may leave if the user has moved on to something else.
    public let readable: TimeInterval
    /// When it leaves by itself.
    public let stay: TimeInterval

    /// - Parameter duration: How long the user wants cards to stay.
    public init(keyCount: Int, duration: TimeInterval) {
        readable = Self.appearing + Self.perKey * Double(keyCount) + Self.reading
        stay = max(duration, readable)
    }
}
