import Foundation

/// The shortcuts an app publishes in its menus, grouped by menu.
///
/// Reading them from the app itself covers every app without a list to maintain, and they are always
/// in the user's language, for their keyboard, and for the version they have.
public struct AppCommands: Equatable, Sendable {
    public struct Group: Identifiable, Equatable, Sendable {
        public let id: Int
        public let menu: String
        public let tips: [Tip]
    }

    public let groups: [Group]
    /// The commands whose menu items have an identifier that doesn't depend on the language.
    public let byIdentifier: [String: Tip]
    /// False if the app took too long to answer.
    public let isComplete: Bool
    private let byName: [String: Tip?]

    /// - Parameter menus: Each menu's title and its commands, in order, including those in submenus.
    public init(menus: [(title: String, tips: [Tip])] = [], byIdentifier: [String: Tip] = [:], isComplete: Bool = true) {
        self.byIdentifier = byIdentifier
        self.isComplete = isComplete
        groups = menus.enumerated().compactMap { index, menu in
            var seen: Set<Tip> = []
            let tips = menu.tips.filter { seen.insert($0).inserted }
            return tips.isEmpty ? nil : Group(id: index, menu: menu.title, tips: tips)
        }
        // Two commands can share a name but not a shortcut. Then a button with that name is ambiguous.
        byName = Dictionary(groups.flatMap(\.tips).map { (Self.normalized($0.text), Optional($0)) }) { $0?.id == $1?.id ? $0 : nil }
    }

    /// - Parameters:
    ///   - appleMenu: The Apple menu's items. They only count for `byIdentifier`, because every app has them.
    ///   - menus: The app's own menus, in order, with the items of their submenus.
    ///   - nibs: The app's files that may contain these menus.
    public init(appleMenu: [MenuItem], menus: [(title: String, items: [MenuItem])], nibs: [MenuNib], titles: CommandTitles, isComplete: Bool) {
        // Positions are only meaningful in the right file: the one that has an item at most of them.
        let items = menus.flatMap(\.items)
        let positions = items.count { MenuNib.position($0.identifier) != nil }
        let best = nibs.map { nib in (nib, items.count { nib.item(matching: $0) != nil }) }.max { $0.1 < $1.1 }
        let nib = best.flatMap { $0.1 * 4 >= positions * 3 && positions > 0 ? [$0.0] : nil } ?? []

        var byIdentifier: [String: Tip] = [:]
        func tip(_ item: MenuItem) -> Tip? {
            guard let tip = Tip(item, icons: item.icons(nibs: nib, titles: titles)) else { return nil }
            // Some identifiers carry state, as in "NewWindow?isDefaultProfile=true". Variants of a command follow it.
            for name in [String(item.identifier.prefix { $0 != "?" }), nib.first?.item(matching: item)?.command] {
                if let name, !name.isEmpty, byIdentifier[name] == nil { byIdentifier[name] = tip }
            }
            return tip
        }
        _ = appleMenu.compactMap(tip)
        let tips = menus.map { (title: $0.title, tips: $0.items.compactMap(tip)) }
        self.init(menus: tips, byIdentifier: byIdentifier, isComplete: isComplete)
    }

    /// The command that a button with one of these names stands for.
    public func command(named names: [String]) -> Tip? {
        names.lazy.map { Self.normalized(.literal($0)) }.filter { !$0.isEmpty }.compactMap { byName[$0] ?? nil }.first
    }

    /// "New Tab…" in a menu and "New tab" on a button are the same command.
    private static func normalized(_ text: TipText) -> String {
        if case .literal(let name) = text { normalized(name) } else { "" }
    }

    static func normalized(_ name: String) -> String {
        name.folding(options: .caseInsensitive, locale: nil)
            .trimmingCharacters(in: .whitespacesAndNewlines.union(CharacterSet(charactersIn: ".…\u{200E}\u{200F}")))
    }
}

extension TipCatalog {
    /// The identifiers under which a tip counts as learned: its own, and those of built-in tips with the same keys.
    public func learnedIDs(for tip: Tip) -> Set<String> {
        Set(groups.flatMap(\.tips).filter { Set($0.keys) == Set(tip.keys) }.map(\.id)).union([tip.id])
    }
}
