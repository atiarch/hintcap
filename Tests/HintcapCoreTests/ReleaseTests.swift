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
        Data(#"{"tag_name": "\#(tag)", "assets": [{"name": "notes.txt", "browser_download_url": "https://example.com/a"}, {"name": "\#(asset)", "browser_download_url": "https://example.com/b"}]}"#.utf8)
    }

    @Test func readsGitHubsResponse() {
        let release = Release(json: json())
        #expect(release?.version == Version("0.2.0"))
        #expect(release?.archive == URL(string: "https://example.com/b"))
    }

    @Test func ignoresUnusableResponses() {
        #expect(Release(json: json(tag: "nightly")) == nil)
        #expect(Release(json: json(asset: "Other.zip")) == nil)
        #expect(Release(json: Data(#"{"message": "Not Found"}"#.utf8)) == nil)
    }
}
