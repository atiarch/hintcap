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
    public var menuVirtualKey: Int?
    public var menuModifiers = 0
    /// Dock items only.
    public var isRunning = false
    public var appURL: URL?

    public init() {}
}

/// Decides which hint, if any, a clicked element deserves.
public struct ClickClassifier: Sendable {
    private let catalog: TipCatalog
    private let unavailable: Set<String>

    /// - Parameter unavailable: Tips that don't work with the user's settings.
    public init(catalog: TipCatalog, unavailable: Set<String> = []) {
        self.catalog = catalog
        self.unavailable = unavailable
    }

    public func hint(for element: ClickedElement, frontmostApp: URL?, learned: Set<String>) -> Hint? {
        if element.role == "AXMenuItem" { return menuHint(for: element, learned: learned) }
        return controlHint(for: element, frontmostApp: frontmostApp)
            ?? browserHint(identifier: element.identifier)
    }

    private func menuHint(for element: ClickedElement, learned: Set<String>) -> Hint? {
        guard element.isEnabled, let tip = Tip(MenuItem(
            title: element.title, identifier: element.identifier, character: element.menuCharacter, glyph: element.menuGlyph,
            virtualKey: element.menuVirtualKey, modifiers: element.menuModifiers))
        else { return nil }
        return hint(forCommand: tip, learned: learned)
    }

    /// A menu command's own shortcut, unless the user knows those keys already.
    public func hint(forCommand command: Tip, learned: Set<String>) -> Hint? {
        catalog.learnedIDs(for: command).isDisjoint(with: learned) ? Hint(command, .hasShortcut) : nil
    }

    private func controlHint(for element: ClickedElement, frontmostApp: URL?) -> Hint? {
        switch element.subrole {
        case "AXCloseButton": return hint("close")
        case "AXMinimizeButton", "AXMinimizedWindowDockItem": return hint("hideApp", .insteadOfMinimizing)
        case "AXFullScreenButton": return hint("fullScreen")
        case "AXTabButton": return hint("tabByNumber")
        case "AXSearchField":
            return catalog["find"].map { Hint(Tip(id: $0.id, keys: $0.keys, text: .localized("tip.searchField"), icons: $0.icons), .hasShortcut) }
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
        unavailable.contains(id) ? nil : catalog[id].map { Hint($0, reason) }
    }
}
