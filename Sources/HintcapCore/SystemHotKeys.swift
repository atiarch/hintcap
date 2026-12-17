/// The keyboard shortcuts of macOS itself.
///
/// Reading them keeps the tips right for every keyboard layout, and for people who changed
/// or turned off a shortcut.
public enum SystemHotKeys {
    /// A shortcut the user changed, from the `com.apple.symbolichotkeys` domain.
    public struct Entry: Equatable, Sendable {
        public let isEnabled: Bool
        /// Character code, virtual key code and modifier flags. Empty if macOS stores none.
        public let parameters: [Int]

        public init(isEnabled: Bool, parameters: [Int]) {
            self.isEnabled = isEnabled
            self.parameters = parameters
        }
    }

    /// A shortcut that is in effect, from `CopySymbolicHotKeys`. That list doesn't say what a shortcut does.
    public struct Active: Equatable, Sendable {
        public let keyCode: Int
        /// Carbon modifier flags.
        public let modifiers: Int

        public init(keyCode: Int, modifiers: Int) {
            self.keyCode = keyCode
            self.modifiers = modifiers
        }
    }

    /// Which tip each shortcut in System Settings > Keyboard > Keyboard Shortcuts belongs to.
    private static let numbered = [
        27: "cycleWindows", 28: "captureScreen", 30: "captureArea", 31: "copyArea", 64: "spotlight", 184: "captureTools",
        190: "quickNote", 237: "fillScreen", 239: "restoreSize", 240: "tileHalf", 248: "tilePair",
    ]
    /// Shortcuts that are macOS's own too, but can't be changed there.
    private static let fixed = ["switchApp", "forceQuit", "fullScreen", "emoji", "controlCenter", "showNotifications"]

    private static let modifiers: [(Int, Key)] = [
        (1 << 23, .fn), (1 << 18, .control), (1 << 20, .command), (1 << 19, .option), (1 << 17, .shift),
    ]
    private static let carbonModifiers: [(Int, Key)] = [
        (1 << 17, .fn), (1 << 12, .control), (1 << 8, .command), (1 << 11, .option), (1 << 9, .shift),
    ]
    private static let keyCodes: [Int: Key] = [
        36: .enter, 48: .tab, 49: .space, 51: .delete, 53: .escape, 123: .left, 124: .right, 125: .down, 126: .up,
    ]
    /// What the keys type on a US keyboard, for layouts that need ⇧ for digits or have no Latin letters.
    private static let usCharacters = [
        3: "F", 8: "C", 12: "Q", 15: "R", 20: "3", 21: "4", 23: "5", 45: "N", 50: "`",
    ]
    private static let cycleWindowsKeyCode = 50
    private static let noCharacter = 0xFFFF

    /// - Parameters:
    ///   - stored: What the user changed, by the shortcut's number.
    ///   - active: Everything in effect. Empty if it couldn't be read.
    ///   - character: What a key types on the user's keyboard, in uppercase.
    public static func facts(stored: [Int: Entry], active: [Active] = [], character: (_ keyCode: Int) -> String? = { _ in nil }) -> TipFacts {
        var facts = TipFacts()
        // macOS moves this one to whatever key is above Tab.
        if let key = character(cycleWindowsKeyCode) { facts.keys["cycleWindows"] = [.command, .character(key)] }

        var undecided = fixed
        for (number, tip) in numbered {
            guard let entry = stored[number] else { undecided.append(tip); continue }
            if !entry.isEnabled {
                facts.unavailable.insert(tip)
            } else if let keys = keys(entry.parameters) {
                facts.keys[tip] = keys
            }
        }

        let inEffect = Set(active.flatMap { hotKey -> [Set<Key>] in
            let modifiers = carbonModifiers.filter { hotKey.modifiers & $0.0 != 0 }.map(\.1)
            let keys = keyCodes[hotKey.keyCode].map { [$0] }
                ?? [character(hotKey.keyCode), usCharacters[hotKey.keyCode]].compactMap { $0.map(Key.character) }
            return keys.map { Set(modifiers + [$0]) }
        })
        guard !inEffect.isEmpty else { return facts }
        let factory = TipCatalog()
        for tip in undecided {
            guard let keys = facts.keys[tip] ?? factory[tip]?.keys, !inEffect.contains(Set(keys)) else { continue }
            facts.unavailable.insert(tip)
        }
        return facts
    }

    private static func keys(_ parameters: [Int]) -> [Key]? {
        guard parameters.count == 3 else { return nil }
        let key: Key
        if let named = keyCodes[parameters[1]] {
            key = named
        } else if parameters[0] != noCharacter, parameters[0] > 0x20, let scalar = Unicode.Scalar(parameters[0]) {
            key = .character(String(scalar).uppercased())
        } else {
            return nil
        }
        return modifiers.filter { parameters[2] & $0.0 != 0 }.map(\.1) + [key]
    }
}
