import Testing
@testable import HintcapCore

struct AppCommandsTests {
    private func tip(_ title: String, _ key: String, _ modifiers: Int = 0) -> Tip {
        Tip(MenuItem(title: title, character: key, modifiers: modifiers))!
    }

    @Test func buttonsMatchCommandsByName() {
        let commands = AppCommands(menus: [("File", [tip("New Tab", "T"), tip("Open Location…", "L")]), ("Help", [])])
        #expect(commands.groups.map(\.menu) == ["File"])
        #expect(commands.command(named: ["", "New tab"])?.keys == [.command, .character("T")])
        #expect(commands.command(named: ["Open location"])?.keys == [.command, .character("L")])
        #expect(commands.command(named: ["New"]) == nil)
        #expect(commands.command(named: ["", "…"]) == nil)
    }

    @Test func namesWithDifferentShortcutsAreAmbiguous() {
        let commands = AppCommands(menus: [("File", [tip("Close", "W"), tip("Close", "W", 1), tip("Save", "S"), tip("Save", "S")])])
        #expect(commands.command(named: ["Close"]) == nil)
        #expect(commands.command(named: ["Save"]) != nil)
        #expect(commands.groups[0].tips.count == 3)
    }

    @Test func buttonsFindCommandsWithLongNames() throws {
        let name = String(repeating: "Long name ", count: 8) + "end"
        let command = try #require(Tip(MenuItem(title: name, character: "L")))
        #expect(AppCommands(menus: [("File", [command])]).command(named: [name]) == command)
    }

    @Test func knowingTheKeysCoversEveryAppThatUsesThem() {
        let catalog = TipCatalog()
        let close = tip("Close Window", "W")
        #expect(catalog.learnedIDs(for: close) == ["close", "menu:command+W"])
        let classifier = ClickClassifier(catalog: catalog)
        #expect(classifier.hint(forCommand: close, learned: []) != nil)
        #expect(classifier.hint(forCommand: close, learned: ["close"]) == nil)
        #expect(classifier.hint(forCommand: close, learned: ["menu:command+W"]) == nil)
    }
}

struct WindowCommandTests {
    private let commands = AppCommands(
        appleMenu: [],
        menus: [
            ("Biçim", [MenuItem(title: "Sol", identifier: "alignLeft:", character: "L")]),
            ("Pencere", [
                MenuItem(title: "Sol", identifier: "_zoomLeft:", virtualKey: 123, modifiers: 28),
                MenuItem(title: "Çeyrekler", identifier: "_zoomQuarters:"),
            ]),
        ],
        nibs: [], titles: CommandTitles(), isComplete: true)

    @Test func panelOptionsAreFoundInTheWindowMenu() {
        let left = commands.windowCommand(named: "Sol")
        #expect(left?.keys == [.fn, .control, .left])
        #expect(left?.text == .literal("Pencere › Sol"))
        #expect(commands.windowCommand(named: "Çeyrekler") == nil, "has no shortcut")
    }

    @Test func otherCommandsKeepTheirNames() {
        for tip in commands.groups[0].tips { #expect(commands.standalone(tip) == tip) }
    }
}
