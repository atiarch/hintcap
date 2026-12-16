public enum TipText: Hashable, Sendable {
    /// A key in Localizable.strings.
    case localized(String)
    /// Text that is already in the user's language, such as a menu item's title.
    case literal(String)
}

public struct Tip: Identifiable, Hashable, Sendable {
    public let id: String
    public let keys: [Key]
    public let text: TipText

    public init(id: String, keys: [Key], text: TipText? = nil) {
        self.id = id
        self.keys = keys
        self.text = text ?? .localized("tip.\(id)")
    }

    public var isGesture: Bool {
        keys.contains { if case .gesture = $0 { true } else { false } }
    }
}

public struct TipGroup: Identifiable, Sendable {
    public let id: String
    public let tips: [Tip]
}

/// Why a hint is on screen. Shown as the small line above the tip.
public enum HintReason: String, CaseIterable, Sendable {
    case firstGoal, reminder, shorterWay, hasShortcut, insteadOfMinimizing
}

public struct Hint: Equatable, Sendable {
    public let tip: Tip
    public let reason: HintReason

    public init(_ tip: Tip, _ reason: HintReason) {
        self.tip = tip
        self.reason = reason
    }
}
