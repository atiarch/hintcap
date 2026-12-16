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

    @Test func windowCycleKeyFollowsTheKeyboard() {
        #expect(TipCatalog(windowCycleKey: "<")["cycleWindows"]?.keys == [.command, .character("<")])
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

    @Test func everythingTheCatalogShowsHasText() throws {
        let english = try Self.strings("en")
        let catalog = TipCatalog()
        var needed = catalog.groups.map { "group.\($0.id)" } + HintReason.allCases.map { "reason.\($0.rawValue)" }
        for tip in catalog.groups.flatMap(\.tips) {
            if case .localized(let key) = tip.text { needed.append(key) }
            for case .gesture(let step) in tip.keys { needed.append("gesture.\(step)") }
        }
        #expect(needed.filter { english[$0] == nil } == [])
    }
}
