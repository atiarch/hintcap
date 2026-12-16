import Foundation
import Testing
@testable import HintcapCore

struct MenuShortcutTests {
    @Test func decodesModifiersInPressingOrder() {
        #expect(MenuShortcut.decode(character: "n", glyph: nil, modifiers: 0b00001) == [.command, .shift, .character("N")])
        #expect(MenuShortcut.decode(character: "I", glyph: nil, modifiers: 0b00010) == [.command, .option, .character("I")])
        #expect(MenuShortcut.decode(character: "S", glyph: nil, modifiers: 0b00100) == [.control, .command, .character("S")])
        #expect(MenuShortcut.decode(character: "F", glyph: nil, modifiers: 0b11000) == [.fn, .character("F")])
    }

    @Test func decodesKeysWithoutACharacter() {
        #expect(MenuShortcut.decode(character: "", glyph: 0x17, modifiers: 0) == [.command, .delete])
        #expect(MenuShortcut.decode(character: " ", glyph: nil, modifiers: 0) == [.command, .space])
    }

    @Test func ignoresWhatCannotBeShown() {
        #expect(MenuShortcut.decode(character: nil, glyph: nil, modifiers: 0) == nil)
        #expect(MenuShortcut.decode(character: "", glyph: nil, modifiers: 0) == nil)
        #expect(MenuShortcut.decode(character: "\u{F704}", glyph: nil, modifiers: 0) == nil)
        #expect(MenuShortcut.decode(character: "A", glyph: nil, modifiers: 0b01000) == nil)
    }

    @Test func uppercasesIndependentlyOfTheUsersLanguage() {
        #expect(MenuShortcut.decode(character: "i", glyph: nil, modifiers: 0) == [.command, .character("I")])
    }
}

struct ClickClassifierTests {
    private let classifier = ClickClassifier(catalog: TipCatalog())
    private let finder = URL(filePath: "/System/Library/CoreServices/Finder.app")
    private let mail = URL(filePath: "/System/Applications/Mail.app")

    private func hint(learned: Set<String> = [], _ configure: (inout ClickedElement) -> Void) -> Hint? {
        var element = ClickedElement()
        configure(&element)
        return classifier.hint(for: element, frontmostApp: finder, learned: learned)
    }

    @Test func menuItemTeachesItsOwnShortcut() {
        let save: (inout ClickedElement) -> Void = { $0.role = "AXMenuItem"; $0.title = "Save"; $0.menuCharacter = "S" }
        #expect(hint(save)?.tip == Tip(id: "menu:command+S", keys: [.command, .character("S")], text: .literal("Save")))
        #expect(hint { save(&$0); $0.isEnabled = false } == nil)
        #expect(hint { save(&$0); $0.menuCharacter = nil } == nil)
    }

    @Test func menuItemRespectsLearnedShortcuts() {
        let close: (inout ClickedElement) -> Void = { $0.role = "AXMenuItem"; $0.title = "Close"; $0.menuCharacter = "W" }
        #expect(hint(close) != nil)
        #expect(hint(learned: ["close"], close) == nil)
    }

    @Test func longMenuTitlesAreShortened() {
        let result = hint { $0.role = "AXMenuItem"; $0.title = String(repeating: "x", count: 80); $0.menuCharacter = "S" }
        guard case .literal(let title) = result?.tip.text else { Issue.record("expected a literal title"); return }
        #expect(title.count == 44 && title.hasSuffix("…"))
    }

    @Test func dockItemDependsOnTheAppsState() {
        func dock(_ app: URL, running: Bool) -> String? {
            hint { $0.subrole = "AXApplicationDockItem"; $0.appURL = app; $0.isRunning = running }?.tip.id
        }
        #expect(dock(mail, running: true) == "switchApp")
        #expect(dock(mail, running: false) == "spotlight")
        #expect(dock(finder, running: true) == nil)
        #expect(hint { $0.subrole = "AXTrashDockItem" } == nil)
    }

    @Test(arguments: [
        ("AXCloseButton", "close"), ("AXMinimizeButton", "hideApp"), ("AXFullScreenButton", "fullScreen"),
        ("AXTabButton", "tabByNumber"), ("AXSearchField", "find"), ("AXMinimizedWindowDockItem", "hideApp"),
    ]) func controls(subrole: String, tip: String) {
        #expect(hint { $0.subrole = subrole }?.tip.id == tip)
    }

    @Test(arguments: [
        ("WEB_BROWSER_ADDRESS_AND_SEARCH_FIELD", "addressBar"), ("BackButton", "swipeBack"),
        ("NewTabButton", "newTab"), ("TabOverviewButton?state=1", "tabOverview"), ("ReloadButton", "reload"),
    ]) func safariToolbar(identifier: String, tip: String) {
        #expect(hint { $0.identifier = identifier }?.tip.id == tip)
    }
}

struct HintPolicyTests {
    private let close = Tip(id: "close", keys: [])
    private let hide = Tip(id: "hideApp", keys: [])
    private let menu = Tip(id: "menu:command+S", keys: [])
    private let start = Date(timeIntervalSinceReferenceDate: 0)

    @Test func spacesHintsOut() {
        var policy = HintPolicy()
        let shown = [(close, 0.0), (hide, 1), (hide, 4), (close, 10), (close, 21)].map { tip, seconds in
            policy.shouldShow(tip, learned: [], timesShown: 0, now: start + seconds)
        }
        #expect(shown == [true, false, true, false, true])
    }

    @Test func skipsLearnedTips() {
        var policy = HintPolicy()
        let shown = policy.shouldShow(close, learned: ["close"], timesShown: 0, now: start)
        #expect(!shown)
    }

    @Test(arguments: [(7, true), (8, false)]) func retiresMenuHints(timesShown: Int, expected: Bool) {
        var policy = HintPolicy()
        let shown = policy.shouldShow(menu, learned: [], timesShown: timesShown, now: start)
        #expect(shown == expected)
    }
}

struct CardPlacementTests {
    private let frame = CGRect(x: 0, y: 84, width: 2304, height: 1182)
    private let size = CGSize(width: 422, height: 72)

    @Test func restsAtTheBottomCenterWithoutAClick() {
        let placement = CardPlacement(click: nil, size: size, visibleFrame: frame)
        #expect(placement.origin == CGPoint(x: 941, y: 108))
    }

    @Test(arguments: [
        CGPoint(x: 1150, y: 45), CGPoint(x: 2290, y: 45), CGPoint(x: 290, y: 1240),
        CGPoint(x: 20, y: 1250), CGPoint(x: 2290, y: 100), CGPoint(x: 1150, y: 675),
    ]) func staysOnScreenAndOffTheClick(click: CGPoint) {
        let placement = CardPlacement(click: click, size: size, visibleFrame: frame)
        let card = CGRect(origin: placement.origin, size: size)
        #expect(frame.contains(card))
        #expect(!card.contains(click))
        #expect((0...1).contains(placement.anchorX))
        #expect(placement.growsDownward == (click.y > card.maxY))
    }
}
