/// What this Mac says about the built-in tips. It takes precedence over what Hintcap assumes.
public struct TipFacts: Equatable, Sendable {
    public var keys: [String: [Key]] = [:]
    /// Tips whose shortcut is turned off or doesn't exist here.
    public var unavailable: Set<String> = []
    /// Apple's own wording, for languages Hintcap isn't translated into.
    public var titles: [String: String] = [:]
    public var icons: [String: [CommandIcon]] = [:]

    public init(
        keys: [String: [Key]] = [:], unavailable: Set<String> = [], titles: [String: String] = [:],
        icons: [String: [CommandIcon]] = [:]
    ) {
        self.keys = keys
        self.unavailable = unavailable
        self.titles = titles
        self.icons = icons
    }

    /// Where both know something, `other` wins.
    public func merging(_ other: TipFacts) -> TipFacts {
        TipFacts(
            keys: keys.merging(other.keys) { $1 },
            unavailable: unavailable.union(other.unavailable),
            titles: titles.merging(other.titles) { $1 },
            icons: icons.merging(other.icons) { $1 })
    }
}
