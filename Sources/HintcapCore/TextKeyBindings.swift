/// The keys that move and delete in text, from AppKit's key binding files.
public enum TextKeyBindings {
    private static let commands = [
        "deleteWord": "deleteWordBackward:", "deleteLine": "deleteToBeginningOfLine:", "jumpWord": "moveWordLeft:",
        "jumpLine": "moveToLeftEndOfLine:", "jumpDocument": "moveToBeginningOfDocument:", "selectWord": "moveWordLeftAndModifySelection:",
    ]
    private static let modifiers: [Character: Key] = ["^": .control, "@": .command, "~": .option, "$": .shift]
    private static let named: [Character: Key] = [
        "\u{8}": .delete, "\u{7F}": .delete, "\u{F700}": .up, "\u{F701}": .down, "\u{F702}": .left, "\u{F703}": .right,
    ]

    /// - Parameters:
    ///   - system: AppKit's bindings, from a shortcut such as "@~x" to a command. Empty if they couldn't be read.
    ///   - user: The user's own bindings, which take precedence.
    public static func facts(system: [String: String], user: [String: String] = [:]) -> TipFacts {
        guard !system.isEmpty else { return TipFacts() }
        var bindings: [Set<Key>: String] = [:]
        for (shortcut, command) in system { if let keys = keys(shortcut) { bindings[keys] = command } }
        for (shortcut, command) in user { if let keys = keys(shortcut) { bindings[keys] = command } }

        var facts = TipFacts()
        let factory = TipCatalog()
        for (tip, command) in commands {
            guard let expected = factory[tip]?.keys, bindings[Set(expected)] != command else { continue }
            let others = bindings.filter { $0.value == command }.keys.map(ordered)
            // The shortest is the one people use; the rest is only there to always pick the same.
            if let best = others.min(by: { ($0.count, $0.map(\.token).joined()) < ($1.count, $1.map(\.token).joined()) }) {
                facts.keys[tip] = best
            } else {
                facts.unavailable.insert(tip)
            }
        }
        return facts
    }

    private static func keys(_ shortcut: String) -> Set<Key>? {
        guard let last = shortcut.last else { return nil }
        let prefix = shortcut.dropLast().compactMap { modifiers[$0] }
        guard prefix.count == shortcut.count - 1 else { return nil }
        return Set(prefix + [named[last] ?? .character(last.uppercased())])
    }

    private static func ordered(_ keys: Set<Key>) -> [Key] {
        let order: [Key] = [.control, .command, .option, .shift]
        return order.filter(keys.contains) + keys.subtracting(order)
    }
}
