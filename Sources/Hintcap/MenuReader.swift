import AppKit
import HintcapCore

/// Reads the shortcuts in an app's menus through the accessibility API.
nonisolated enum MenuReader {
    private static let maxDepth = 5
    /// An app that doesn't answer must not keep us waiting.
    private static let timeLimit: TimeInterval = 2

    /// Off the main thread, because it can take a fifth of a second.
    @concurrent static func read(_ pid: pid_t) async -> AppCommands { commands(of: pid) }

    static func commands(of pid: pid_t) -> AppCommands {
        let app = AXUIElementCreateApplication(pid)
        guard let bar: AXUIElement = app.element(kAXMenuBarAttribute) else { return AppCommands(isComplete: false) }
        var reader = Reader(deadline: .now + timeLimit)
        let menus = reader.children(of: bar).map { menu in
            let title: String = reader.isComplete ? menu.value(kAXTitleAttribute) ?? "" : ""
            return (title: title, items: reader.items(in: menu))
        }
        return AppCommands(
            appleMenu: menus.first?.items ?? [], menus: Array(menus.dropFirst()), nibs: nibs(of: pid), titles: titles,
            isComplete: reader.isComplete)
    }

    private struct Reader {
        let deadline: Date
        var isComplete = true

        /// Gives up on an app that doesn't answer, because its other items wouldn't either.
        mutating func children(of element: AXUIElement) -> [AXUIElement] {
            guard isComplete else { return [] }
            var children: CFTypeRef?
            if AXUIElementCopyAttributeValue(element, kAXChildrenAttribute as CFString, &children) == .cannotComplete { isComplete = false }
            return children as? [AXUIElement] ?? []
        }

        mutating func items(in element: AXUIElement, depth: Int = 0) -> [MenuItem] {
            guard depth < maxDepth else { return [] }
            return children(of: element).flatMap { child -> [MenuItem] in
                // Checked for every item, because each one can make us wait.
                if Date.now >= deadline { isComplete = false }
                guard isComplete else { return [] }
                // One request for all of them, because there can be hundreds of items.
                let values = child.values([
                    kAXTitleAttribute, kAXIdentifierAttribute, kAXMenuItemCmdCharAttribute, kAXMenuItemCmdGlyphAttribute,
                    kAXMenuItemCmdVirtualKeyAttribute, kAXMenuItemCmdModifiersAttribute,
                ])
                let item = MenuItem(
                    title: values[0] as? String ?? "", identifier: values[1] as? String ?? "", character: values[2] as? String,
                    glyph: values[3] as? Int, virtualKey: values[4] as? Int, modifiers: values[5] as? Int ?? 0)
                return [item] + items(in: child, depth: depth + 1)
            }
        }
    }

    // MARK: Icons

    /// The files in which the app may keep its menus.
    private static func nibs(of pid: pid_t) -> [MenuNib] {
        guard let resources = NSRunningApplication(processIdentifier: pid)?.bundleURL?.appending(path: "Contents/Resources") else { return [] }
        let files = [resources, resources.appending(path: "Base.lproj")].flatMap {
            (try? FileManager.default.contentsOfDirectory(at: $0, includingPropertiesForKeys: [.fileSizeKey])) ?? []
        }
        return files.filter { $0.pathExtension == "nib" && $0.lastPathComponent.contains("Menu") }.compactMap { file in
            guard let size = try? file.resourceValues(forKeys: [.fileSizeKey]).fileSize, size < 5_000_000,
                  let data = try? Data(contentsOf: file) else { return nil }
            return MenuNib([UInt8](data))
        }
    }

    private static let titles: CommandTitles = {
        let tables = ["MenuCommands", "Undo", "NSTextViewContextMenu"].map {
            SystemTexts.table("/System/Library/Frameworks/AppKit.framework/Resources/\($0).loctable")
        }
        return CommandTitles(tables.reduce(into: [:]) { $0.merge($1) { first, _ in first } })
    }()
}

nonisolated extension AXUIElement {
    func value<T>(_ attribute: String, as type: T.Type = T.self) -> T? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(self, attribute as CFString, &value) == .success else { return nil }
        return value as? T
    }

    /// Always returns one entry per attribute. Missing values are error markers that match no useful type.
    func values(_ attributes: [String]) -> [Any?] {
        var values: CFArray?
        guard AXUIElementCopyMultipleAttributeValues(self, attributes as CFArray, [], &values) == .success,
              let values = values as? [Any], values.count == attributes.count else { return attributes.map { _ in nil } }
        return values
    }

    func element(_ attribute: String) -> AXUIElement? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(self, attribute as CFString, &value) == .success,
              let value, CFGetTypeID(value) == AXUIElementGetTypeID() else { return nil }
        return unsafeDowncast(value, to: AXUIElement.self)
    }

    /// With the origin at the top left of the main screen, as the accessibility API has it.
    var frame: CGRect {
        var origin = CGPoint.zero, size = CGSize.zero
        guard let position: AXValue = value(kAXPositionAttribute), let extent: AXValue = value(kAXSizeAttribute),
              AXValueGetValue(position, .cgPoint, &origin), AXValueGetValue(extent, .cgSize, &size) else { return .zero }
        return CGRect(origin: origin, size: size)
    }

    var children: [AXUIElement] { value(kAXChildrenAttribute) ?? [] }
}
