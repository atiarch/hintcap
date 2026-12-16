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
        case .character, .gesture: nil
        }
    }

    /// The small name printed below the symbol, as on the keyboard.
    var legend: String? {
        switch self {
        case .command, .option, .control, .shift, .fn, .tab, .delete, .enter, .escape, .space: localized("key.\(token)")
        case .left, .right, .up, .down, .character, .gesture: nil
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
        case .fn, .space: localized("key.\(token)")
        case .character, .gesture: label ?? ""
        }
    }
}

extension Tip {
    var title: String {
        switch text {
        case .localized(let key): localized(key)
        case .literal(let value): value
        }
    }
}

extension HintReason {
    var title: String { localized("reason.\(rawValue)") }
}
