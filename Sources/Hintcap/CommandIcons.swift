import AppKit
import HintcapCore

extension Tip {
    /// The icon macOS or the app itself uses for this command, if there is one.
    var icon: NSImage? { icons.lazy.compactMap(CommandIcons.image).first }
}

private enum CommandIcons {
    private static var cache: [CommandIcon: NSImage?] = [:]

    static func image(for icon: CommandIcon) -> NSImage? {
        if let known = cache[icon] { return known }
        let image = switch icon {
        case .command(let name): NSMenuItem(title: "", action: Selector((name)), keyEquivalent: "").image
        case .symbol(let name): NSImage(systemSymbolName: name, accessibilityDescription: nil)
        }
        cache[icon] = image
        return image
    }
}
