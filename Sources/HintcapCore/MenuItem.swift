/// A menu item as the accessibility API describes it.
public struct MenuItem: Equatable, Sendable {
    public var title: String
    /// Often the item's command, such as "copy:", and never in the user's language.
    public var identifier: String
    public var character: String?
    public var glyph: Int?
    public var virtualKey: Int?
    public var modifiers: Int

    public init(title: String, identifier: String = "", character: String? = nil, glyph: Int? = nil, virtualKey: Int? = nil, modifiers: Int = 0) {
        self.title = title
        self.identifier = identifier
        self.character = character
        self.glyph = glyph
        self.virtualKey = virtualKey
        self.modifiers = modifiers
    }

    /// Where its icon may be found, the surest place first.
    func icons(nibs: [MenuNib] = [], titles: CommandTitles = CommandTitles()) -> [CommandIcon] {
        let nibItem = nibs.lazy.compactMap { $0.item(matching: self) }.first
        let named = identifier.hasSuffix(":") ? identifier
            : MenuNib.position(identifier) == nil ? CommandName.derived(from: identifier) : nil
        return [nibItem?.symbol.map(CommandIcon.symbol), nibItem?.command.map(CommandIcon.command), named.map(CommandIcon.command),
                titles.command(titled: title).map(CommandIcon.command)].compactMap { $0 }
    }
}

extension Tip {
    private static let maxTitleLength = 44

    /// A title from a menu, at a length that fits on a card.
    public static func shortened(_ title: String) -> String {
        title.count > maxTitleLength ? title.prefix(maxTitleLength - 1) + "…" : title
    }

    /// A menu command, identified by its shortcut. Nil if it has none, or one that can't be shown.
    public init?(_ item: MenuItem, icons: [CommandIcon]? = nil) {
        guard !item.title.isEmpty, let keys = MenuShortcut.decode(
            character: item.character, glyph: item.glyph, virtualKey: item.virtualKey, modifiers: item.modifiers) else { return nil }
        self.init(
            id: HintPolicy.menuPrefix + keys.map(\.token).joined(separator: "+"), keys: keys, text: .literal(item.title),
            icons: icons ?? item.icons())
    }
}
