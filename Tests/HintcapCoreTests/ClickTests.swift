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

    @Test func decodesKeysThatNeedNoCommand() {
        #expect(MenuShortcut.decode(character: "\u{F70A}", glyph: 0x75, modifiers: 0b01001) == [.shift, .character("F7")])
        #expect(MenuShortcut.decode(character: "\u{8}", glyph: 0x17, modifiers: 0b01000) == [.delete])
        #expect(MenuShortcut.decode(character: "\u{1F310}", glyph: 0x95, modifiers: 0b01000) == [.fn])
        #expect(MenuShortcut.decode(character: "\u{1F3A4}", glyph: 0x96, modifiers: 0b01000) == [.microphone])
    }

    /// Window tiling reports its arrow keys only this way.
    @Test func decodesVirtualKeys() {
        #expect(MenuShortcut.decode(character: "", glyph: nil, virtualKey: 123, modifiers: 0b11100) == [.fn, .control, .left])
        #expect(MenuShortcut.decode(character: "", glyph: nil, virtualKey: 999, modifiers: 0) == nil)
    }

    @Test func ignoresWhatCannotBeShown() {
        #expect(MenuShortcut.decode(character: nil, glyph: nil, modifiers: 0) == nil)
        #expect(MenuShortcut.decode(character: "", glyph: nil, modifiers: 0) == nil)
        #expect(MenuShortcut.decode(character: "\u{F8FE}", glyph: nil, modifiers: 0) == nil)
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

    @Test func longTitlesAreShortened() {
        let title = Tip.shortened(String(repeating: "x", count: 80))
        #expect(title.count == 44 && title.hasSuffix("…"))
        #expect(Tip.shortened("Close") == "Close")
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

    @Test func repeatsATipOnlyAfterAWhile() {
        var policy = HintPolicy()
        let shown = [(close, 0.0), (hide, 0.2), (hide, 4), (close, 10), (close, 21)].map { tip, seconds in
            policy.shouldShow(tip, for: .click, learned: [], timesShown: 0, now: start + seconds)
        }
        #expect(shown == [true, true, false, false, true])
    }

    @Test func aRestingPointerLeavesTimeToReadTheCardOfAClick() {
        var policy = HintPolicy()
        let shown = [(close, HintPolicy.Trigger.click, 0.0), (hide, .hover, 1), (hide, .hover, 2)].map { tip, trigger, seconds in
            policy.shouldShow(tip, for: trigger, learned: [], now: start + seconds)
        }
        #expect(shown == [true, false, true])
    }

    @Test func cardsLeaveEarlyOnlyOnceTheyWereRead() {
        let timing = CardTiming(keyCount: 2, duration: 5)
        #expect(timing.stay == 5)
        #expect(abs(timing.readable - 1.5) < 0.001)
        // Lighting many keys up takes longer than a short stay.
        let long = CardTiming(keyCount: 8, duration: 1)
        #expect(long.stay == long.readable)
    }

    @Test func missionControlRepeatsRarely() {
        var policy = HintPolicy()
        let shown = [0.0, 25, 599, 601].map { seconds in
            policy.shouldShow(hide, for: .missionControl, learned: [], now: start + seconds)
        }
        #expect(shown == [true, false, false, true])
    }

    @Test func clicksNeedNotWaitForARestingPointer() {
        var policy = HintPolicy()
        let shown = [(close, HintPolicy.Trigger.hover, 0.0), (hide, .click, 1), (close, .hover, 60), (close, .click, 61)].map { tip, trigger, seconds in
            policy.shouldShow(tip, for: trigger, learned: [], now: start + seconds)
        }
        #expect(shown == [true, true, false, true])
    }

    @Test func skipsLearnedTips() {
        var policy = HintPolicy()
        let shown = policy.shouldShow(close, for: .click, learned: ["close"], timesShown: 0, now: start)
        #expect(!shown)
    }

    @Test(arguments: [(7, true), (8, false)]) func retiresMenuHints(timesShown: Int, expected: Bool) {
        var policy = HintPolicy()
        let shown = policy.shouldShow(menu, for: .click, learned: [], timesShown: timesShown, now: start)
        #expect(shown == expected)
    }
}

struct CardPlacementTests {
    private let frame = CGRect(x: 0, y: 95, width: 2304, height: 1171)
    private let size = CGSize(width: 300, height: 46)

    private func place(_ element: CGRect, pointer: CGPoint, opening: CardAnchor.Opening = .nothing) -> CardPlacement {
        CardPlacement(anchor: .element(element, pointer: pointer, opening: opening), size: size, visibleFrame: frame)
    }

    @Test func centersOnTheElementWhereverThePointerIs() {
        let button = CGRect(x: 900, y: 1000, width: 40, height: 30)
        let placements = [901, 920, 939].map { place(button, pointer: CGPoint(x: $0, y: 1015)) }
        #expect(placements.allSatisfy { $0.origin == CGPoint(x: 770, y: 1038) && !$0.isBelowAnchor })
    }

    @Test func followsThePointerOnWideElements() {
        let bar = CGRect(x: 400, y: 1200, width: 1500, height: 30)
        #expect(place(bar, pointer: CGPoint(x: 500, y: 1215)).origin.x == 350)
    }

    @Test func goesBelowWhereThereIsNoRoomAbove() {
        let button = CGRect(x: 900, y: 1225, width: 40, height: 30), pointer = CGPoint(x: 920, y: 1240)
        #expect(place(button, pointer: pointer).origin.y == 1171)
        #expect(place(button, pointer: pointer).isBelowAnchor)
        #expect(place(button, pointer: pointer, opening: .tooltip).origin.y == 1149)
        #expect(place(button, pointer: pointer, opening: .windowPanel).origin.y == 953)
    }

    @Test func staysClearOfTheWindowPanel() {
        func place(_ panel: CGRect) -> CardPlacement { CardPlacement(anchor: .windowPanel(panel), size: size, visibleFrame: frame) }
        #expect(place(CGRect(x: 600, y: 800, width: 240, height: 192)).origin == CGPoint(x: 570, y: 746))
        #expect(place(CGRect(x: 600, y: 110, width: 240, height: 192)).origin == CGPoint(x: 570, y: 310))
    }

    @Test func clearsTheDocksLabels() {
        let icon = CGRect(x: 500, y: 14, width: 72, height: 72)
        for opening in [CardAnchor.Opening.nothing, .tooltip] {
            let placement = place(icon, pointer: CGPoint(x: 510, y: 60), opening: opening)
            #expect(placement.origin == CGPoint(x: 386, y: 139))
        }
    }

    @Test(arguments: [CGPoint(x: 5, y: 1250), CGPoint(x: 2300, y: 1250), CGPoint(x: 2300, y: 100), CGPoint(x: 3, y: 45)])
    func staysOnScreen(pointer: CGPoint) {
        let placement = CardPlacement(anchor: .pointer(pointer), size: size, visibleFrame: frame)
        let card = CGRect(origin: placement.origin, size: size)
        #expect(frame.contains(card))
        #expect(!card.contains(pointer))
    }

    @Test(arguments: [(1500, 1350), (2290, 1992), (nil, 1992)] as [(CGFloat?, CGFloat)])
    func hangsFromTheMenuBarIcon(iconX: CGFloat?, x: CGFloat) {
        let placement = CardPlacement(anchor: .menuBar(iconX: iconX), size: size, visibleFrame: frame)
        #expect(placement.origin == CGPoint(x: x, y: 1212))
    }

    @Test func restsAtTheBottomCenter() {
        #expect(CardPlacement(anchor: .bottom, size: size, visibleFrame: frame).origin == CGPoint(x: 1002, y: 119))
    }
}

struct UnavailableTipTests {
    @Test func gesturesThatAreOffAreNotTaught() {
        var back = ClickedElement()
        back.role = "AXButton"
        back.identifier = "BackButton"
        func tip(_ unavailable: Set<String>) -> String? {
            ClickClassifier(catalog: TipCatalog(), unavailable: unavailable).hint(for: back, frontmostApp: nil, learned: [])?.tip.id
        }
        #expect(tip([]) == "swipeBack")
        #expect(tip(["swipeBack"]) == nil)
    }
}

struct HintSettingsTests {
    @Test func positionsOverrideTheNaturalPlace() {
        let click = CardAnchor.pointer(.zero)
        #expect(CardPosition.pointer.anchor(click, iconX: 5) == click)
        #expect(CardPosition.menuBar.anchor(click, iconX: 5) == .menuBar(iconX: 5))
        #expect(CardPosition.menuBar.anchor(.bottom, iconX: 5) == .bottom, "Mission Control covers the menu bar")
        #expect(CardPosition.bottom.anchor(.menuBar(iconX: 5), iconX: 5) == .bottom)
    }

    @Test(arguments: [(HintFrequency.often, 5.0), (.normal, 21), (.rarely, 121)]) func frequencyChangesTheGap(frequency: HintFrequency, gap: TimeInterval) {
        var policy = HintPolicy()
        let tip = Tip(id: "close", keys: []), start = Date(timeIntervalSinceReferenceDate: 0)
        let shown = [0, gap - 2, gap].map { policy.shouldShow(tip, for: .click, learned: [], frequency: frequency, now: start + $0) }
        #expect(shown == [true, false, true])
    }
}

struct TrackpadSettingsTests {
    private func unavailable(trackpad: [String: Int] = [:], dock: [String: Int] = [:], global: [String: Int] = [:]) -> Set<String> {
        TrackpadSettings(trackpad: { trackpad[$0] }, dock: { dock[$0] }, global: { global[$0] }).unavailableTips
    }

    @Test func factorySettingsOnlyLackTapToDrag() {
        #expect(unavailable() == ["tapDrag"])
        #expect(unavailable(trackpad: ["Clicking": 1, "Dragging": 1]) == [])
    }

    @Test func threeFingerDragReplacesThreeFingerSwipes() {
        let off = unavailable(trackpad: ["TrackpadThreeFingerVertSwipeGesture": 0, "TrackpadThreeFingerHorizSwipeGesture": 0])
        #expect(off == ["tapDrag", "missionControl", "appWindows", "switchSpace"])
    }

    @Test func gesturesTurnedOffOneByOne() {
        #expect(unavailable(dock: ["showAppExposeGestureEnabled": 0]).contains("appWindows"))
        #expect(unavailable(global: ["AppleEnableSwipeNavigateWithScrolls": 0]).contains("swipeBack"))
        #expect(unavailable(global: ["com.apple.trackpad.forceClick": 0]).contains("lookUp"))
        #expect(unavailable(trackpad: ["TrackpadTwoFingerFromRightEdgeSwipeGesture": 0]).contains("notificationCenter"))
    }

    @Test func everyGestureItKnowsIsInTheCatalog() {
        let allOff = TrackpadSettings(trackpad: { $0 == "ForceSuppressed" ? 1 : 0 }, dock: { _ in 0 }, global: { _ in 0 }).unavailableTips
        let catalog = TipCatalog()
        #expect(allOff.filter { catalog[$0]?.isGesture != true } == [])
    }
}
