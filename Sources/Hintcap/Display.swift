import HintcapCore

extension Key {
    /// Apple's own symbol for the key (SF Symbols).
    var symbolName: String? {
        switch self {
        case .command: "command"
        case .option: "option"
        case .control: "control"
        case .shift: "shift"
        case .fn: "globe"
        case .tab: "arrow.right.to.line"
        case .delete: "delete.left"
        case .enter: "return"
        case .escape: "escape"
        case .space: "space"
        case .left: "arrow.left"
        case .right: "arrow.right"
        case .up: "arrow.up"
        case .down: "arrow.down"
        case .volume: "speaker.wave.2"
        case .microphone: "microphone"
        case .character, .gesture: nil
        }
    }

    /// The small name printed below the symbol, as on the keyboard.
    var legend: String? {
        switch self {
        case .command, .option, .control, .shift, .fn, .tab, .delete, .enter, .escape, .space, .volume: localized("key.\(token)")
        case .left, .right, .up, .down, .microphone, .character, .gesture: nil
        }
    }

    var label: String? {
        switch self {
        case .character(let value): value
        case .gesture(let name): localized("gesture.\(name)")
        default: nil
        }
    }

    var isGesture: Bool { if case .gesture = self { true } else { false } }

    /// Compact form for menus, matching how macOS writes shortcuts.
    var menuText: String {
        switch self {
        case .command: "⌘"
        case .option: "⌥"
        case .control: "⌃"
        case .shift: "⇧"
        case .tab: "⇥"
        case .delete: "⌫"
        case .enter: "↩"
        case .escape: "⎋"
        case .left: "←"
        case .right: "→"
        case .up: "↑"
        case .down: "↓"
        case .fn: "\u{1F310}\u{FE0E} "
        case .space: localized("key.space")
        case .volume: " " + localized("key.volume")
        case .microphone: "\u{1F3A4}\u{FE0E}"
        case .character, .gesture: label ?? ""
        }
    }
}

extension Tip {
    /// The whole shortcut in one line: "⇧⌘T", or the steps of a gesture.
    var shortcutText: String {
        let order = ["fn", "control", "option", "shift", "command"]   // the order macOS writes modifiers in
        let sorted = keys.filter { order.contains($0.token) }.sorted { order.firstIndex(of: $0.token)! < order.firstIndex(of: $1.token)! }
        let others = keys.filter { !order.contains($0.token) }
        let text = (sorted + others).map(\.menuText).joined(separator: isGesture ? " " : "")
        return isGesture ? text.prefix(1).localizedUppercase + text.dropFirst() : text
    }

    var title: String {
        switch text {
        case .localized(let key): localized(key)
        case .literal(let value): Tip.shortened(value)
        }
    }
}

extension HintReason {
    var title: String { localized("reason.\(rawValue)") }
}
