import Foundation

/// What the accessibility API reports about the element under the pointer.
public struct ClickedElement: Equatable, Sendable {
    public var role = ""
    public var subrole = ""
    public var identifier = ""
    public var title = ""
    public var isEnabled = true
    public var menuCharacter: String?
    public var menuGlyph: Int?
    public var menuModifiers = 0
    /// Dock items only.
    public var isRunning = false
    public var appURL: URL?

    public init() {}
}

/// Decides which hint, if any, a clicked element deserves.
public struct ClickClassifier: Sendable {
    private static let maxTitleLength = 44
    private let catalog: TipCatalog

    public init(catalog: TipCatalog) { self.catalog = catalog }

    public func hint(for element: ClickedElement, frontmostApp: URL?, learned: Set<String>) -> Hint? {
        if element.role == "AXMenuItem" { return menuHint(for: element, learned: learned) }
        return controlHint(for: element, frontmostApp: frontmostApp)
            ?? browserHint(identifier: element.identifier)
    }

    private func menuHint(for element: ClickedElement, learned: Set<String>) -> Hint? {
        guard element.isEnabled, !element.title.isEmpty,
              let keys = MenuShortcut.decode(character: element.menuCharacter, glyph: element.menuGlyph, modifiers: element.menuModifiers),
              !learned.contains(where: { catalog[$0].map { Set($0.keys) } == Set(keys) })
        else { return nil }
        let title = element.title.count > Self.maxTitleLength
            ? element.title.prefix(Self.maxTitleLength - 1) + "…" : element.title
        return Hint(Tip(id: HintPolicy.menuPrefix + keys.map(\.token).joined(separator: "+"), keys: keys, text: .literal(title)), .hasShortcut)
    }

    private func controlHint(for element: ClickedElement, frontmostApp: URL?) -> Hint? {
        switch element.subrole {
        case "AXCloseButton": return hint("close")
        case "AXMinimizeButton", "AXMinimizedWindowDockItem": return hint("hideApp", .insteadOfMinimizing)
        case "AXFullScreenButton": return hint("fullScreen")
        case "AXTabButton": return hint("tabByNumber")
        case "AXSearchField":
            return catalog["find"].map { Hint(Tip(id: $0.id, keys: $0.keys, text: .localized("tip.searchField")), .hasShortcut) }
        case "AXApplicationDockItem":
            guard element.isRunning else { return hint("spotlight") }
            let isFrontmost = element.appURL != nil && element.appURL?.standardizedFileURL.path == frontmostApp?.standardizedFileURL.path
            return isFrontmost ? nil : hint("switchApp", .shorterWay)
        default: return nil
        }
    }

    /// Safari's toolbar. Other browsers don't publish stable identifiers.
    private func browserHint(identifier: String) -> Hint? {
        // Safari appends state to some identifiers, as in "TabBarTab?isActive=true".
        switch identifier.prefix(while: { $0 != "?" }) {
        case "WEB_BROWSER_ADDRESS_AND_SEARCH_FIELD": hint("addressBar")
        case "BackButton", "ForwardButton": hint("swipeBack")
        case "NewTabButton": hint("newTab")
        case "TabOverviewButton": hint("tabOverview")
        case "ReloadButton": hint("reload")
        default: nil
        }
    }

    private func hint(_ id: String, _ reason: HintReason = .hasShortcut) -> Hint? {
        catalog[id].map { Hint($0, reason) }
    }
}
