import AppKit
import HintcapCore

/// Asks the accessibility API what is under a click. Needs the user's permission.
final class ClickInspector {
    private let queue = DispatchQueue(label: "ClickInspector", qos: .userInteractive)
    private let classifier: ClickClassifier

    init(classifier: ClickClassifier) { self.classifier = classifier }

    /// - Parameter point: Screen position in AppKit coordinates.
    func inspect(_ point: NSPoint, frontmostApp: URL?, learned: Set<String>, completion: @escaping @MainActor (Hint) -> Void) {
        guard let screenHeight = NSScreen.screens.first?.frame.height else { return }
        let position = CGPoint(x: point.x, y: screenHeight - point.y)
        // Off the main thread: a busy app may take its time to answer.
        queue.async { [classifier] in
            guard let hint = Self.hint(at: position, classifier: classifier, frontmostApp: frontmostApp, learned: learned) else { return }
            DispatchQueue.main.async { completion(hint) }
        }
    }

    private nonisolated static func hint(at position: CGPoint, classifier: ClickClassifier, frontmostApp: URL?, learned: Set<String>) -> Hint? {
        let system = AXUIElementCreateSystemWide()
        AXUIElementSetMessagingTimeout(system, 0.3)
        var element: AXUIElement?
        guard AXUIElementCopyElementAtPosition(system, Float(position.x), Float(position.y), &element) == .success else { return nil }
        // The click may land on an icon inside a button, so look at a few ancestors too.
        for _ in 0..<4 {
            guard let current = element else { return nil }
            let description = ClickedElement(current)
            log.debug("element \(description.role, privacy: .public) \(description.subrole, privacy: .public) \(description.identifier, privacy: .private)")
            if let hint = classifier.hint(for: description, frontmostApp: frontmostApp, learned: learned) { return hint }
            element = current.parent
        }
        return nil
    }
}

private extension AXUIElement {
    nonisolated func value<T>(_ attribute: String, as type: T.Type = T.self) -> T? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(self, attribute as CFString, &value) == .success else { return nil }
        return value as? T
    }

    nonisolated var parent: AXUIElement? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(self, kAXParentAttribute as CFString, &value) == .success,
              let value, CFGetTypeID(value) == AXUIElementGetTypeID() else { return nil }
        return unsafeDowncast(value, to: AXUIElement.self)
    }
}

private extension ClickedElement {
    nonisolated init(_ element: AXUIElement) {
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
            menuModifiers = element.value(kAXMenuItemCmdModifiersAttribute) ?? 0
        } else if subrole == kAXApplicationDockItemSubrole {
            isRunning = element.value(kAXIsApplicationRunningAttribute) ?? false
            appURL = element.value(kAXURLAttribute)
        }
    }
}
