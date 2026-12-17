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
    /// Where the command's icon may be found, the surest place first.
    public let icons: [CommandIcon]

    public init(id: String, keys: [Key], text: TipText? = nil, icons: [CommandIcon] = []) {
        self.id = id
        self.keys = keys
        self.text = text ?? .localized("tip.\(id)")
        self.icons = icons
    }

    public var isGesture: Bool {
        keys.contains { if case .gesture = $0 { true } else { false } }
    }
}

public struct TipGroup: Identifiable, Sendable {
    public let id: String
    public let tips: [Tip]

    public init(id: String, tips: [Tip]) {
        self.id = id
        self.tips = tips
    }
}

/// Why a hint is on screen.
public enum HintReason: String, CaseIterable, Sendable {
    case firstGoal, reminder, shorterWay, hasShortcut, insteadOfMinimizing

    /// Usually the moment says it all. These need a few words next to the tip.
    public var needsExplanation: Bool { self == .firstGoal || self == .insteadOfMinimizing }
}

public struct Hint: Equatable, Sendable {
    public let tip: Tip
    public let reason: HintReason

    public init(_ tip: Tip, _ reason: HintReason) {
        self.tip = tip
        self.reason = reason
    }
}
