import Foundation
import Testing
@testable import HintcapCore

struct TipCatalogTests {
    private let catalog = TipCatalog()

    @Test func teachingOrderCoversEveryTipOnce() {
        let ids = catalog.groups.flatMap(\.tips).map(\.id)
        #expect(Set(ids) == Set(TipCatalog.teachingOrder))
        #expect(ids.count == TipCatalog.teachingOrder.count)
        #expect(catalog.count == ids.count)
    }

    @Test func learnedTipsMakeRoomForTheNextOnes() {
        #expect(catalog.current(learned: []).map(\.id) == ["switchApp", "hideApp", "appWindows"])
        #expect(catalog.current(learned: ["hideApp"]).map(\.id) == ["switchApp", "appWindows", "reopenTab"])
        #expect(catalog.current(learned: Set(TipCatalog.teachingOrder)).isEmpty)
    }
}

struct LocalizationTests {
    private static let resources = URL(filePath: #filePath).deletingLastPathComponent()
        .appending(path: "../../Resources").standardizedFileURL

    private static func strings(_ language: String) throws -> [String: String] {
        let data = try Data(contentsOf: resources.appending(path: "\(language).lproj/Localizable.strings"))
        return try #require(PropertyListSerialization.propertyList(from: data, format: nil) as? [String: String])
    }

    private static let languages = (try? FileManager.default.contentsOfDirectory(atPath: resources.path))?
        .filter { $0.hasSuffix(".lproj") }.map { String($0.dropLast(6)) }.sorted() ?? []

    @Test func englishAndTurkishAreIncluded() {
        #expect(Self.languages.contains("en") && Self.languages.contains("tr"))
    }

    @Test(arguments: languages) func translationIsComplete(language: String) throws {
        let translation = try Self.strings(language)
        #expect(Set(translation.keys) == Set(try Self.strings("en").keys))
        #expect(translation.values.allSatisfy { !$0.isEmpty })
    }

    /// Catches both missing texts and ones that nothing uses any more.
    @Test func interfaceTextsMatchTheCode() throws {
        let sources = Self.resources.deletingLastPathComponent().appending(path: "Sources/Hintcap")
        let code = try FileManager.default.contentsOfDirectory(at: sources, includingPropertiesForKeys: nil)
            .map { try String(contentsOf: $0, encoding: .utf8) }.joined()
        let pattern = /"((?:menu|window|shortcuts|hints|general|update)\.[A-Za-z.]+)"/
        let used = Set(code.matches(of: pattern).map { String($0.1) })
        let defined = Set(try Self.strings("en").keys.filter { $0.wholeMatch(of: /(?:menu|window|shortcuts|hints|general|update)\..+/) != nil })
        #expect(used == defined)
    }

    @Test func everythingTheCatalogShowsHasText() throws {
        let english = try Self.strings("en")
        let catalog = TipCatalog()
        var needed = catalog.groups.map { "group.\($0.id)" } + HintReason.allCases.filter(\.needsExplanation).map { "reason.\($0.rawValue)" }
        for tip in catalog.groups.flatMap(\.tips) {
            if case .localized(let key) = tip.text { needed.append(key) }
            for case .gesture(let step) in tip.keys { needed.append("gesture.\(step)") }
        }
        #expect(needed.filter { english[$0] == nil } == [])
    }
}

struct GestureClipTests {
    @Test func trackpadGesturesHaveAClip() {
        let gestures = TipCatalog().groups.flatMap(\.tips).filter { $0.keys.allSatisfy { if case .gesture = $0 { true } else { false } } }
        let missing = gestures.map(\.id).filter { GestureClip(tip: $0, naturalScrolling: true) == nil }
        #expect(missing == ["tapDrag"], "the movie doesn't have it")
        #expect(GestureClip(tip: "switchApp", naturalScrolling: true) == nil)
    }

    @Test func swipesFollowTheScrollDirection() {
        #expect(GestureClip(tip: "swipeBack", naturalScrolling: true)?.chapter == "SwipeBetweenPages-2F-Natural")
        #expect(GestureClip(tip: "swipeBack", naturalScrolling: false)?.chapter == "SwipeBetweenPages-2F")
    }
}
