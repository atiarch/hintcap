import Foundation

/// Decodes the shortcut a menu item advertises through the accessibility API.
public enum MenuShortcut {
    /// Bits of `AXMenuItemCmdModifiers`. Command is implied unless `noCommand` is set.
    private struct Modifiers: OptionSet {
        let rawValue: Int
        static let shift = Modifiers(rawValue: 1 << 0)
        static let option = Modifiers(rawValue: 1 << 1)
        static let control = Modifiers(rawValue: 1 << 2)
        static let noCommand = Modifiers(rawValue: 1 << 3)
        static let fn = Modifiers(rawValue: 1 << 4)
    }

    private static let glyphs: [Int: Key] = [
        0x02: .tab, 0x09: .space, 0x0B: .enter, 0x0D: .enter, 0x17: .delete, 0x1B: .escape,
        0x64: .left, 0x65: .right, 0x68: .up, 0x6A: .down,
    ]
    private static let controlCharacters: [String: Key] = [
        " ": .space, "\u{8}": .delete, "\u{7F}": .delete, "\r": .enter, "\t": .tab, "\u{1B}": .escape,
    ]

    /// Returns nil when the item has no shortcut, or one that can't be shown.
    public static func decode(character: String?, glyph: Int?, modifiers: Int) -> [Key]? {
        guard let key = glyph.flatMap({ glyphs[$0] }) ?? character.flatMap(key(for:)) else { return nil }
        let flags = Modifiers(rawValue: modifiers)
        var keys: [Key] = []
        if flags.contains(.fn) { keys.append(.fn) }
        if flags.contains(.control) { keys.append(.control) }
        if !flags.contains(.noCommand) { keys.append(.command) }
        if flags.contains(.option) { keys.append(.option) }
        if flags.contains(.shift) { keys.append(.shift) }
        return keys.isEmpty ? nil : keys + [key]
    }

    private static func key(for character: String) -> Key? {
        if let key = controlCharacters[character] { return key }
        // Function keys arrive as private-use characters without a printable form.
        let isPrintable = !character.isEmpty && character.unicodeScalars.allSatisfy {
            $0.value > 0x20 && !(0xF700...0xF8FF).contains($0.value)
        }
        // Not the user's locale: Turkish would turn "i" into "İ", which is not the key's label.
        return isPrintable ? .character(character.uppercased(with: Locale(identifier: "en_US_POSIX"))) : nil
    }
}
