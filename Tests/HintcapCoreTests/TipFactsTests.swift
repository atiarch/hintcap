import Testing
@testable import HintcapCore

struct SystemHotKeysTests {
    /// Values as macOS stores them on a Mac with a Turkish keyboard and otherwise factory settings.
    private static let stored: [Int: [Int]] = [
        28: [51, 20, 1_179_648], 30: [52, 21, 1_179_648], 31: [52, 21, 1_441_792], 64: [65535, 49, 1_048_576],
        184: [53, 23, 1_179_648], 190: [113, 12, 8_388_608], 237: [102, 3, 8_650_752], 239: [114, 15, 8_650_752],
        240: [65535, 123, 8_650_752], 248: [65535, 123, 8_781_824],
    ]
    /// The same shortcuts and the fixed ones, as `CopySymbolicHotKeys` lists them.
    private static let active: [SystemHotKeys.Active] = [
        (53, 0x900), (48, 0x100), (50, 0x100), (20, 0x300), (21, 0x300), (21, 0x1300), (49, 0x1100), (49, 0x100), (23, 0x300),
        (12, 0x20000), (3, 0x20000), (8, 0x20000), (45, 0x20000), (3, 0x21000), (15, 0x21000), (123, 0x21000), (123, 0x21200),
    ].map { .init(keyCode: $0.0, modifiers: $0.1) }

    private func catalog(_ stored: [Int: SystemHotKeys.Entry]) -> TipCatalog { TipCatalog(SystemHotKeys.facts(stored: stored)) }

    @Test func factorySettingsMatchTheBuiltInKeys() {
        let read = catalog(Self.stored.mapValues { .init(isEnabled: true, parameters: $0) })
        for tip in TipCatalog().groups.flatMap(\.tips) { #expect(read[tip.id].map { Set($0.keys) } == Set(tip.keys)) }
        #expect(catalog([27: .init(isEnabled: true, parameters: [60, 50, 1_048_576])])["cycleWindows"]?.keys == [.command, .character("<")])
    }

    @Test func followsWhatTheUserChanged() {
        let changed = catalog([64: .init(isEnabled: true, parameters: [65535, 49, 524_288]), 28: .init(isEnabled: false, parameters: [])])
        #expect(changed["spotlight"]?.keys == [.option, .space])
        #expect(changed["captureScreen"] == nil)
        #expect(!changed.current(learned: [], limit: 100).contains { $0.id == "captureScreen" })
    }

    @Test func ignoresEntriesItCannotRead() {
        #expect(catalog([64: .init(isEnabled: true, parameters: [65535, 65535, 0])])["spotlight"]?.keys == [.command, .space])
        #expect(catalog([64: .init(isEnabled: true, parameters: [])])["spotlight"]?.keys == [.command, .space])
    }

    @Test func everythingInEffectIsTaught() {
        #expect(SystemHotKeys.facts(stored: [:], active: Self.active).unavailable.isEmpty)
        // French keyboards type digits with ⇧; Russian ones have no Latin letters.
        #expect(SystemHotKeys.facts(stored: [:], active: Self.active) { [20: "\"", 21: "'", 23: "(", 3: "А"][$0] }.unavailable.isEmpty)
    }

    @Test func whatIsNotInEffectIsNotTaught() {
        let withoutControlCenter = Self.active.filter { $0.keyCode != 8 }
        #expect(SystemHotKeys.facts(stored: [:], active: withoutControlCenter).unavailable == ["controlCenter"])
        #expect(SystemHotKeys.facts(stored: [:], active: []).unavailable.isEmpty, "an unreadable list proves nothing")
        // A shortcut the user set is theirs, even if the list spells it differently.
        let custom = SystemHotKeys.facts(stored: [64: .init(isEnabled: true, parameters: [65535, 49, 524_288])], active: Self.active)
        #expect(custom.unavailable.isEmpty)
    }

    @Test func cyclingWindowsFollowsTheKeyboard() {
        let facts = SystemHotKeys.facts(stored: [:], active: Self.active) { $0 == 50 ? "<" : nil }
        #expect(facts.keys["cycleWindows"] == [.command, .character("<")])
        #expect(facts.unavailable.isEmpty)
    }
}

struct TextKeyBindingsTests {
    private static let system = [
        "~\u{7F}": "deleteWordBackward:", "~\u{8}": "deleteWordBackward:", "@\u{7F}": "deleteToBeginningOfLine:", "~\u{F702}": "moveWordLeft:",
        "@\u{F702}": "moveToLeftEndOfLine:", "@\u{F700}": "moveToBeginningOfDocument:", "~$\u{F702}": "moveWordLeftAndModifySelection:",
    ]

    @Test func appKitsBindingsMatchTheBuiltInKeys() {
        #expect(TextKeyBindings.facts(system: Self.system) == TipFacts())
        #expect(TextKeyBindings.facts(system: [:]) == TipFacts(), "an unreadable file proves nothing")
    }

    @Test func followsTheUsersBindings() {
        let facts = TextKeyBindings.facts(system: Self.system, user: ["~\u{F702}": "noop:", "^b": "moveWordLeft:", "@\u{F700}": "noop:"])
        #expect(facts.keys == ["jumpWord": [.control, .character("B")]])
        #expect(facts.unavailable == ["jumpDocument"])
    }
}

struct MenuTipsTests {
    private func tip(_ title: String, _ key: String, _ modifiers: Int = 0) -> Tip {
        Tip(MenuItem(title: title, character: key, modifiers: modifiers))!
    }
    private var finderMenu: [Tip] {
        [tip("Trash", "\u{8}"), tip("Move", "V", 2), tip("Go", "G", 1), tip("Downloads", "L", 2), tip("Dupliquer", "D"),
         tip("New", "N", 1), tip("From Selection", "N", 4), Tip(MenuItem(title: "Up", glyph: 0x68))!]
    }

    @Test func safarisCommandsAreFoundInAnyLanguage() {
        let commands = AppCommands(byIdentifier: ["OpenLocation": tip("Ouvrir…", "K"), "HideApplication": tip("Masquer Safari", "H")])
        let facts = MenuTips.facts(app: "com.apple.Safari", commands: commands)
        #expect(facts.keys == ["addressBar": [.command, .character("K")], "hideApp": [.command, .character("H")]])
        #expect(facts.titles == ["addressBar": "Ouvrir"])
        #expect(facts.unavailable.isEmpty)
    }

    @Test func findersShortcutsMustBeInItsMenus() {
        func facts(_ tips: [Tip], isComplete: Bool = true) -> TipFacts {
            MenuTips.facts(app: "com.apple.finder", commands: AppCommands(menus: [("File", tips)], isComplete: isComplete))
        }
        #expect(facts(finderMenu).unavailable.isEmpty)
        #expect(facts(finderMenu).titles["duplicate"] == "Dupliquer")
        let without = finderMenu.filter { $0.text != .literal("Dupliquer") }
        #expect(facts(without).unavailable == ["duplicate"])
        #expect(facts(without, isComplete: false).unavailable.isEmpty)
        #expect(facts([]).unavailable.isEmpty)
    }

    @Test func everyMappedTipExists() {
        let catalog = TipCatalog()
        for id in Array(SystemTexts.shortcuts.keys) + Array(SystemTexts.gestures.keys) { #expect(catalog[id] != nil, "\(id)") }
    }

    @Test func applesWordingReplacesOurs() {
        let facts = SystemTexts.facts(shortcutTable: ["Fill": "Remplir"], gestureTable: ["GNAME_ROTATE": "Faire pivoter"])
        let catalog = TipCatalog(facts)
        #expect(catalog["fillScreen"]?.text == .literal("Remplir"))
        #expect(catalog["rotate"]?.text == .literal("Faire pivoter"))
        #expect(catalog["close"]?.text == .localized("tip.close"))
    }
}
