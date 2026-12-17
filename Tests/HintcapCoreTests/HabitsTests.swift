import CoreGraphics
import Foundation
import Testing
@testable import HintcapCore

struct HabitsTests {
    private let start = Date(timeIntervalSinceReferenceDate: 0)
    private let day: TimeInterval = 24 * 60 * 60

    @Test func frequentClicksComeFirst() {
        var habits = Habits()
        for hour in 0..<3 { habits.recordClick("reload", now: start + Double(hour) * 3600) }
        habits.recordClick("close", now: start)
        let frequent = habits.frequentClicks(now: start + day)
        #expect(Array(frequent.keys) == ["reload"])
        #expect(TipCatalog().current(learned: [], frequent: frequent).map(\.id) == ["reload", "switchApp", "hideApp"])
        #expect(TipCatalog().current(learned: ["reload"], frequent: frequent).map(\.id).first == "switchApp")
        #expect(habits.frequentClicks(now: start + 30 * day).isEmpty, "old habits fade")
    }

    @Test func commandsBelongToTheirApp() {
        var habits = Habits()
        for _ in 0..<3 { habits.recordClick("menu:command+D", in: "com.apple.Notes", now: start) }
        for _ in 0..<4 { habits.recordClick("menu:command+E", in: "com.apple.Notes", now: start) }
        #expect(habits.frequentCommands(in: "com.apple.Notes", now: start) == ["menu:command+E", "menu:command+D"])
        #expect(habits.frequentCommands(in: "com.apple", now: start).isEmpty)
        #expect(habits.frequentClicks(now: start).isEmpty)
    }

    @Test func whatIsDoneByKeyboardIsMastered() {
        var habits = Habits()
        for day in 0..<3 {
            #expect(habits.mastered(now: start + Double(day) * self.day).isEmpty)
            for _ in 0..<2 { habits.recordKeyboard("switchApp", now: start + Double(day) * self.day) }
        }
        let now = start + 2 * day
        #expect(habits.mastered(now: now) == ["switchApp"])
        habits.recordClick("switchApp", now: now)
        #expect(habits.mastered(now: now) == ["switchApp"], "one click is no relapse")
        habits.recordClick("switchApp", now: now)
        #expect(habits.mastered(now: now).isEmpty)
    }

    @Test func manyTimesInOneDayIsNotMastery() {
        var habits = Habits()
        for _ in 0..<50 { habits.recordKeyboard("hideApp", now: start) }
        #expect(habits.mastered(now: start).isEmpty)
    }

    @Test func masteredTipsCanBeLearnedAgain() {
        var habits = Habits()
        for day in 0..<9 { habits.recordKeyboard("hideApp", now: start + Double(day) * self.day) }
        #expect(habits.mastered(now: start + 8 * day) == ["hideApp"])
        habits.forgetKeyboard(["hideApp"])
        #expect(habits.mastered(now: start + 8 * day).isEmpty)
    }

    @Test func staysSmallAndSurvivesSaving() throws {
        var habits = Habits()
        for _ in 0..<3 { habits.recordClick("close", now: start) }
        for index in 0..<400 { habits.recordClick("menu:\(index)", in: "app", now: start) }
        #expect(habits.frequentClicks(now: start).keys.contains("close"), "only rare ones are dropped")
        let data = try JSONEncoder().encode(habits)
        #expect(data.count < 40_000)
        #expect(try JSONDecoder().decode(Habits.self, from: data) == habits)
    }
}

struct KeyboardUseTests {
    private func tip(_ event: KeyboardUse.Event, click: Double = 60, key: Double = 60, modifier: Double = 60) -> String? {
        KeyboardUse(sinceClick: click, sinceKey: key, sinceModifier: modifier).tip(for: event)
    }

    @Test func switchingApps() {
        #expect(tip(.switchedApp(previousIsGone: false), key: 0.4, modifier: 0.1) == "switchApp")
        #expect(tip(.switchedApp(previousIsGone: false), click: 0.1) == nil, "Dock")
        #expect(tip(.switchedApp(previousIsGone: true), key: 0.2, modifier: 0.1) == nil, "after ⌘Q or ⌘H")
        #expect(tip(.switchedApp(previousIsGone: false), key: 0.1, modifier: 8) == nil, "Spotlight")
        #expect(tip(.switchedApp(previousIsGone: false)) == nil, "trackpad")
        #expect(tip(.switchedApp(previousIsGone: false), click: 2, key: 5, modifier: 0.1) == nil, "⌘-click")
    }

    @Test func hidingQuittingAndOpening() {
        #expect(tip(.hidApp(wasInFront: true), key: 0.1) == "hideApp")
        #expect(tip(.hidApp(wasInFront: false), key: 0.1) == "hideOthers")
        #expect(tip(.hidApp(wasInFront: true), click: 0.3, key: 0.9) == nil)
        #expect(tip(.quitFrontmostApp, key: 0.8) == "quit")
        #expect(tip(.quitFrontmostApp, click: 0.5) == nil)
        #expect(tip(.quitFrontmostApp) == nil, "a crash")
        #expect(tip(.openedApp, key: 0.8) == "spotlight")
        #expect(tip(.openedApp, click: 1, key: 0.5) == nil)
    }

    @Test func everyTipExists() {
        for id in ["switchApp", "hideApp", "hideOthers", "quit", "spotlight", "tileHalf", "fillScreen"] { #expect(TipCatalog()[id] != nil) }
    }
}

struct WindowArrangementTests {
    private let screen = CGRect(x: 0, y: 25, width: 2000, height: 1000)
    private let free = CGRect(x: 300, y: 200, width: 900, height: 600)

    @Test(arguments: [
        (CGRect(x: 0, y: 25, width: 1000, height: 1000), "tileHalf"), (CGRect(x: 1008, y: 33, width: 984, height: 984), "tileHalf"),
        (CGRect(x: 30, y: 40, width: 1950, height: 970), "fillScreen"), (CGRect(x: 0, y: 25, width: 1300, height: 1000), nil),
        (CGRect(x: 500, y: 25, width: 1000, height: 1000), nil), (CGRect(x: 0, y: 25, width: 1000, height: 500), nil),
    ] as [(CGRect, String?)]) func recognizesPlaces(window: CGRect, expected: String?) {
        #expect(WindowArrangement.tip(before: free, after: window, screen: screen) == expected)
    }

    @Test func aWindowThatWasThereAlreadyDoesNotCount() {
        let left = CGRect(x: 0, y: 25, width: 1000, height: 1000)
        #expect(WindowArrangement.tip(before: left, after: left.offsetBy(dx: 5, dy: 0), screen: screen) == nil)
        #expect(WindowArrangement.tip(before: left, after: left.offsetBy(dx: 1000, dy: 0), screen: screen) == "tileHalf")
        #expect(WindowArrangement.tip(before: free, after: left, screen: .zero) == nil)
    }
}
