import Foundation
import Testing
@testable import HintcapCore

struct ReleaseTests {
    @Test func versionsCompareByNumber() throws {
        let versions = try ["0.9.10", "v0.10.0", "1.0.0"].map { try #require(Version($0)) }
        #expect(versions == versions.sorted())
        #expect(Version("v1.2.3") == Version("1.2.3"))
    }

    @Test(arguments: ["", "1", "1.2", "1.2.3.4", "1.2.x", "1..3", "1.2.3-beta", "-1.2.3", "+1.2.3", "vv1.2.3", "1.2.99999"])
    func rejectsOtherVersions(text: String) {
        #expect(Version(text) == nil)
    }

    private func json(tag: String = "v0.2.0", asset: String = "Hintcap.zip") -> Data {
        Data(#"{"tag_name": "\#(tag)", "body": "Intro\r\n\r\n- One\r\n- Two", "assets": [{"name": "notes.txt", "browser_download_url": "https://example.com/a"}, {"name": "\#(asset)", "browser_download_url": "https://example.com/b"}]}"#.utf8)
    }

    @Test func readsGitHubsResponse() {
        let release = Release(json: json())
        #expect(release?.version == Version("0.2.0"))
        #expect(release?.archive == URL(string: "https://example.com/b"))
        #expect(release?.changes == ["One", "Two"])
    }

    @Test func ignoresUnusableResponses() {
        #expect(Release(json: json(tag: "nightly")) == nil)
        #expect(Release(json: json(asset: "Other.zip")) == nil)
        #expect(Release(json: Data(#"{"message": "Not Found"}"#.utf8)) == nil)
    }
}

struct ChangelogTests {
    private static let root = URL(filePath: #filePath).deletingLastPathComponent().appending(path: "../..").standardizedFileURL

    private static func changelog(_ path: String) throws -> Changelog {
        Changelog(markdown: try String(contentsOf: root.appending(path: path), encoding: .utf8))
    }

    @Test func readsVersionsDatesAndChanges() throws {
        let changelog = Changelog(markdown: """
            # Changelog

            ## Unreleased
            - Not yet

            ## 1.1.0 - 2026-12-31
            ### Added
            - One that goes
              on
            - Two

            ## 1.0.0
            """)
        #expect(changelog.entries.map(\.version.description) == ["1.1.0", "1.0.0"])
        #expect(changelog.entries[0].changes == ["One that goes on", "Two"])
        #expect(changelog.entries[0].date?.formatted(.iso8601.year().month().day()) == "2026-12-31")
        #expect(changelog.entries[1].date == nil)
    }

    @Test func describesTheVersionBeingBuilt() throws {
        let info = try #require(NSDictionary(contentsOf: Self.root.appending(path: "Resources/Info.plist")))
        let entries = try Self.changelog("CHANGELOG.md").entries
        #expect(entries.first?.version == Version(try #require(info["CFBundleShortVersionString"] as? String)))
        #expect(entries.allSatisfy { $0.date != nil && !$0.changes.isEmpty })
    }

    @Test func translationHasEveryChange() throws {
        let english = try Self.changelog("CHANGELOG.md").entries, turkish = try Self.changelog("Resources/tr.lproj/Changelog.md").entries
        #expect(turkish.map(\.version) == english.map(\.version))
        #expect(turkish.map(\.date) == english.map(\.date))
        #expect(turkish.map(\.changes.count) == english.map(\.changes.count))
    }
}
