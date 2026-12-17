import Testing
@testable import HintcapCore

struct CommandIconTests {
    @Test func theIdentifierNamesTheCommand() {
        #expect(MenuItem(title: "", identifier: "closeAll:").icons() == [.command("closeAll:")])
        #expect(MenuItem(title: "", identifier: "SelectAll").icons() == [.command("selectAll:")])
        #expect(MenuItem(title: "", identifier: "_NS:12").icons() == [])
        #expect(MenuItem(title: "").icons() == [])
    }

    @Test func appKitsTitlesNameTheCommandInAnyLanguage() {
        let titles = CommandTitles(["Select All": "Tümünü Seç", "Move to %@": "Şuraya taşı: %@"])
        #expect(MenuItem(title: "Tümünü seç…", identifier: "_NS:1").icons(titles: titles) == [.command("selectAll:")])
        #expect(MenuItem(title: "Şuraya taşı: %@").icons(titles: titles) == [])
    }
}

struct MenuNibTests {
    /// Builds a file with two menu items, "Duplicate" (position 0) and one without an icon (position 1).
    private func file() -> [UInt8] {
        func compact(_ value: Int) -> [UInt8] { [UInt8(value) | 0x80] }
        func word(_ value: Int) -> [UInt8] { (0..<4).map { UInt8(value >> ($0 * 8) & 0xFF) } }
        func text(_ text: String) -> [UInt8] { compact(text.utf8.count) + Array(text.utf8) }
        let keys = ["NSKeyEquiv", "NSImage", "NSResourceName", "NS.bytes", "NSSource", "NSLabel"]
        let classNames = ["NSMenuItem", "NSCustomResource", "NSString", "NSNibControlConnector"]
        func reference(_ key: Int, _ object: Int) -> [UInt8] { compact(key) + [10] + word(object) }
        func data(_ value: String) -> [UInt8] { compact(3) + [8] + text(value) }
        let values: [[UInt8]] = [reference(0, 2), reference(1, 3), reference(0, 5), data("d"), reference(2, 4), data("plus.square"), data("x"),
                      reference(4, 0), reference(5, 7), data("cmdDuplicate:")]
        // Class, first value, number of values.
        let objects: [[Int]] = [[0, 0, 2], [0, 2, 1], [2, 3, 1], [1, 4, 1], [2, 5, 1], [2, 6, 1], [3, 7, 2], [2, 9, 1]]
        let objectBytes: [UInt8] = objects.flatMap { $0.flatMap(compact) }
        let classBytes: [UInt8] = classNames.flatMap { name -> [UInt8] in compact(name.utf8.count) + compact(0) + Array(name.utf8) }
        let tables: [(Int, [UInt8])] = [
            (objects.count, objectBytes),
            (keys.count, keys.flatMap(text)),
            (values.count, values.flatMap { $0 }),
            (classNames.count, classBytes),
        ]
        var header = word(1) + word(10), body: [UInt8] = []
        for (count, bytes) in tables {
            header += word(count) + word(50 + body.count)
            body += bytes
        }
        return Array("NIBArchive".utf8) + header + body
    }

    @Test func readsIconsAndCommands() throws {
        let nib = try #require(MenuNib(file()))
        let duplicate = MenuItem(title: "Çoğalt", identifier: "_NS:0", character: "D")
        #expect(duplicate.icons(nibs: [nib]) == [.symbol("plus.square"), .command("cmdDuplicate:")])
        #expect(MenuItem(title: "Kes", identifier: "_NS:1", character: "X").icons(nibs: [nib]) == [])
        #expect(MenuItem(title: "", identifier: "_NS:0", character: "Q").icons(nibs: [nib]) == [], "another item's position")
        #expect(MenuItem(title: "", identifier: "_NS:99").icons(nibs: [nib]) == [])
    }

    @Test func commandsAreFoundThroughTheFile() throws {
        let nib = try #require(MenuNib(file()))
        func commands(_ items: [MenuItem]) -> AppCommands {
            AppCommands(appleMenu: [], menus: [("File", items)], nibs: [nib], titles: CommandTitles(), isComplete: true)
        }
        let duplicate = MenuItem(title: "Çoğalt", identifier: "_NS:0", character: "J")
        #expect(commands([duplicate]).byIdentifier["cmdDuplicate:"] == nil)
        let moved = MenuItem(title: "Çoğalt", identifier: "_NS:0", glyph: 0x68)
        let facts = MenuTips.facts(app: "com.apple.finder", commands: commands([moved]))
        #expect(facts.keys["duplicate"] == [.command, .up], "follows a changed shortcut")
        let stray = (10..<20).map { MenuItem(title: "\($0)", identifier: "_NS:\($0)", character: "D") }
        #expect(commands([moved] + stray).byIdentifier["cmdDuplicate:"] == nil, "mostly not this file's items")
    }

    @Test func damagedFilesAreRejectedWithoutCrashing() {
        let intact = file()
        #expect(MenuNib([]) == nil)
        #expect(MenuNib(Array("bplist00".utf8)) == nil)
        for length in 0..<intact.count - 14 { #expect(MenuNib(Array(intact.prefix(length))) == nil) }
        for position in intact.indices {
            for value: UInt8 in [0, 0x7F, 0x80, 0xFF] {
                var damaged = intact
                damaged[position] = value
                _ = MenuNib(damaged)
            }
        }
    }
}
