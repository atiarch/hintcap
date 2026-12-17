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
    private static let virtualKeys: [Int: Key] = [
        36: .enter, 48: .tab, 49: .space, 51: .delete, 53: .escape, 123: .left, 124: .right, 125: .down, 126: .up,
    ]
    private static let functionKeys: ClosedRange<UInt32> = 0xF704...0xF726   // F1 to F35
    private static let controlCharacters: [String: Key] = [
        " ": .space, "\u{8}": .delete, "\u{7F}": .delete, "\r": .enter, "\u{3}": .enter, "\t": .tab, "\u{19}": .tab, "\u{1B}": .escape,
        "\u{F700}": .up, "\u{F701}": .down, "\u{F702}": .left, "\u{F703}": .right,
        // As macOS writes them in menus.
        "\u{F728}": .character("⌦"), "\u{F729}": .character("↖"), "\u{F72B}": .character("↘"), "\u{F72C}": .character("⇞"), "\u{F72D}": .character("⇟"),
        "\u{1F310}": .fn, "\u{1F3A4}": .microphone,
    ]

    /// Returns nil when the item has no shortcut, or one that can't be shown.
    public static func decode(character: String?, glyph: Int?, virtualKey: Int? = nil, modifiers: Int) -> [Key]? {
        guard let key = glyph.flatMap({ glyphs[$0] }) ?? character.flatMap(key(for:)) ?? virtualKey.flatMap({ virtualKeys[$0] }) else { return nil }
        let flags = Modifiers(rawValue: modifiers)
        var keys: [Key] = []
        if flags.contains(.fn) { keys.append(.fn) }
        if flags.contains(.control) { keys.append(.control) }
        if !flags.contains(.noCommand) { keys.append(.command) }
        if flags.contains(.option) { keys.append(.option) }
        if flags.contains(.shift) { keys.append(.shift) }
        return keys + [key]
    }

    private static func key(for character: String) -> Key? {
        if let key = controlCharacters[character] { return key }
        if character.unicodeScalars.count == 1, let code = character.unicodeScalars.first?.value, functionKeys.contains(code) {
            return .character("F\(code - functionKeys.lowerBound + 1)")
        }
        // Other special keys arrive as private-use characters without a printable form.
        let isPrintable = !character.isEmpty && character.unicodeScalars.allSatisfy {
            $0.value > 0x20 && !(0xF700...0xF8FF).contains($0.value)
        }
        // Not the user's locale: Turkish would turn "i" into "İ", which is not the key's label.
        return isPrintable ? .character(character.uppercased(with: Locale(identifier: "en_US_POSIX"))) : nil
    }
}
