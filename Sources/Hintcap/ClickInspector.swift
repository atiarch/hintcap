import AppKit
import HintcapCore

/// Asks the accessibility API what is under the pointer. Needs the user's permission.
final class ClickInspector {
    struct Match: Sendable {
        let hint: Hint
        /// Where the element is, in AppKit coordinates.
        let frame: CGRect
        /// The process the element belongs to.
        let owner: pid_t
        /// The panel of the full-screen button, if the element is one of its options.
        let windowPanel: CGRect?
    }

    private let queue = DispatchQueue(label: "ClickInspector", qos: .userInteractive)
    private let lookup = ClickLookup()

    /// - Parameters:
    ///   - point: Screen position in AppKit coordinates.
    ///   - includesMenus: Whether menu items count.
    func inspect(
        _ point: NSPoint, classifier: ClickClassifier, frontmostApp: URL?, learned: Set<String>, includesMenus: Bool = true,
        completion: @escaping @MainActor (Match) -> Void
    ) {
        guard let screenHeight = NSScreen.screens.first?.frame.height else { return }
        let position = CGPoint(x: point.x, y: screenHeight - point.y)
        // Off the main thread: a busy app may take its time to answer.
        queue.async { [lookup] in
            guard let (hint, element) = lookup.hint(
                at: position, classifier: classifier, frontmostApp: frontmostApp, learned: learned, includesMenus: includesMenus) else { return }
            func flipped(_ frame: CGRect) -> CGRect {
                CGRect(x: frame.minX, y: screenHeight - frame.maxY, width: frame.width, height: frame.height)
            }
            let panel = ClickLookup.isWindowOption(ClickedElement(element)) ? ClickLookup.outermostMenu(of: element)?.frame : nil
            var owner: pid_t = 0
            AXUIElementGetPid(element, &owner)
            let match = Match(hint: hint, frame: flipped(element.frame), owner: owner, windowPanel: panel.map(flipped))
            DispatchQueue.main.async { completion(match) }
        }
    }
}

/// The part that runs in the background. Used only from `ClickInspector`'s serial queue.
private nonisolated final class ClickLookup: @unchecked Sendable {
    /// Menus change with what the user does, but not so often that every click should read them again.
    private static let cacheTime: TimeInterval = 60
    private static let buttonRoles: Set = [kAXButtonRole, kAXCheckBoxRole, kAXRadioButtonRole, kAXMenuButtonRole]

    private var cache: (pid: pid_t, commands: AppCommands, readAt: Date)?

    func hint(
        at position: CGPoint, classifier: ClickClassifier, frontmostApp: URL?, learned: Set<String>, includesMenus: Bool
    ) -> (Hint, AXUIElement)? {
        let system = AXUIElementCreateSystemWide()
        var clicked: AXUIElement?
        guard AXUIElementCopyElementAtPosition(system, Float(position.x), Float(position.y), &clicked) == .success else { return nil }
        // The click may land on an icon inside a button, so look at a few ancestors too.
        var element = clicked
        for _ in 0..<4 {
            guard let current = element else { return nil }
            let description = ClickedElement(current)
            log.debug("element \(description.role, privacy: .public) \(description.subrole, privacy: .public) \(description.identifier, privacy: .private)")
            if Self.isWindowOption(description) {
                return windowHint(current, title: description.title, classifier: classifier, learned: learned).map { ($0, current) }
            }
            if !includesMenus, [kAXMenuItemRole, kAXMenuBarItemRole].contains(description.role) { return nil }
            if let hint = classifier.hint(for: description, frontmostApp: frontmostApp, learned: learned) { return (hint, current) }
            if Self.buttonRoles.contains(description.role) {
                return buttonHint(current, classifier: classifier, learned: learned).map { ($0, current) }
            }
            element = current.element(kAXParentAttribute)
        }
        return nil
    }

    /// The options in the panel of a window's full-screen button are menu items, but without shortcuts.
    static func isWindowOption(_ element: ClickedElement) -> Bool {
        element.role == kAXMenuItemRole && element.identifier == "handleMenuItemInvocation:"
    }

    /// Each row of the panel is a menu of its own, inside the panel's menu.
    static func outermostMenu(of item: AXUIElement) -> AXUIElement? {
        var menu: AXUIElement?
        var ancestor = item.element(kAXParentAttribute)
        while let current = ancestor, let role: String = current.value(kAXRoleAttribute), [kAXMenuRole, kAXMenuItemRole].contains(role) {
            if role == kAXMenuRole { menu = current }
            ancestor = current.element(kAXParentAttribute)
        }
        return menu
    }

    private func windowHint(_ option: AXUIElement, title: String, classifier: ClickClassifier, learned: Set<String>) -> Hint? {
        var pid: pid_t = 0
        guard AXUIElementGetPid(option, &pid) == .success, let command = commands(of: pid).windowCommand(named: title) else { return nil }
        return classifier.hint(forCommand: command, learned: learned)
    }

    /// A button often has the same name as a menu command, and the menu knows the shortcut.
    private func buttonHint(_ button: AXUIElement, classifier: ClickClassifier, learned: Set<String>) -> Hint? {
        var pid: pid_t = 0
        guard AXUIElementGetPid(button, &pid) == .success, pid != getpid(),
              button.value(kAXEnabledAttribute) ?? true else { return nil }
        let names = button.values([kAXTitleAttribute, kAXDescriptionAttribute, kAXHelpAttribute]).compactMap { $0 as? String }
        guard names.contains(where: { !$0.isEmpty }), let command = commands(of: pid).command(named: names),
              !isInDialog(button), !isInWebPage(button, of: pid) else { return nil }
        return classifier.hint(forCommand: command, learned: learned)
    }

    private func commands(of pid: pid_t) -> AppCommands {
        if let cache, cache.pid == pid, Date.now.timeIntervalSince(cache.readAt) < Self.cacheTime { return cache.commands }
        let commands = MenuReader.commands(of: pid)
        cache = (pid, commands, .now)
        return commands
    }

    /// "Print" in the print dialog finishes the command. It doesn't start it, as ⌘P would.
    private func isInDialog(_ element: AXUIElement) -> Bool {
        guard let container = element.element(kAXTopLevelUIElementAttribute) else { return false }
        let subrole: String? = container.value(kAXSubroleAttribute)
        return container.value(kAXRoleAttribute) == kAXSheetRole || subrole == kAXDialogSubrole || subrole == kAXSystemDialogSubrole
    }

    /// A button on a web page isn't a command of the browser. In other apps built with web technology it is.
    private func isInWebPage(_ element: AXUIElement, of pid: pid_t) -> Bool {
        guard let app = NSRunningApplication(processIdentifier: pid)?.bundleURL, let anyPage = URL(string: "https://example.com"),
              NSWorkspace.shared.urlsForApplications(toOpen: anyPage).contains(where: { $0.standardizedFileURL == app.standardizedFileURL })
        else { return false }
        var ancestor = element.element(kAXParentAttribute)
        for _ in 0..<60 {
            guard let current = ancestor else { return false }
            if current.value(kAXRoleAttribute) == "AXWebArea" { return true }
            ancestor = current.element(kAXParentAttribute)
        }
        return true
    }
}

private nonisolated extension ClickedElement {
    init(_ element: AXUIElement) {
        self.init()
        role = element.value(kAXRoleAttribute) ?? ""
        subrole = element.value(kAXSubroleAttribute) ?? ""
        identifier = element.value(kAXIdentifierAttribute) ?? ""
        // Read only what the classifier needs for this kind of element.
        if role == kAXMenuItemRole {
            title = element.value(kAXTitleAttribute) ?? ""
            isEnabled = element.value(kAXEnabledAttribute) ?? true
            menuCharacter = element.value(kAXMenuItemCmdCharAttribute)
            menuGlyph = element.value(kAXMenuItemCmdGlyphAttribute)
            menuVirtualKey = element.value(kAXMenuItemCmdVirtualKeyAttribute)
            menuModifiers = element.value(kAXMenuItemCmdModifiersAttribute) ?? 0
        } else if subrole == kAXApplicationDockItemSubrole {
            isRunning = element.value(kAXIsApplicationRunningAttribute) ?? false
            appURL = element.value(kAXURLAttribute)
        }
    }
}
