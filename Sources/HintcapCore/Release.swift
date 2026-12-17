import Foundation

/// A plain `major.minor.patch` version. Anything else, such as a beta, is not a version to update to.
public struct Version: Comparable, Sendable, CustomStringConvertible {
    private let parts: [Int]

    /// Accepts "1.2.3" and the tag form "v1.2.3".
    public init?(_ text: String) {
        let numbers = (text.hasPrefix("v") ? text.dropFirst() : text[...]).split(separator: ".", omittingEmptySubsequences: false)
        let parts = numbers.compactMap { $0.allSatisfy { ("0"..."9").contains($0) } ? UInt16($0).map(Int.init) : nil }
        guard parts.count == 3, numbers.count == 3 else { return nil }
        self.parts = parts
    }

    public var description: String { parts.map(String.init).joined(separator: ".") }
    public static func < (a: Version, b: Version) -> Bool { a.parts.lexicographicallyPrecedes(b.parts) }
}

/// A published version of Hintcap, read from GitHub's "latest release" response.
public struct Release: Equatable, Sendable {
    public static let assetName = "Hintcap.zip"

    public let version: Version
    public let archive: URL
    /// What's new, from the release notes.
    public let changes: [String]

    public init?(json: Data) {
        struct Response: Decodable {
            struct Asset: Decodable { let name: String; let browser_download_url: URL }
            let tag_name: String
            let assets: [Asset]
            let body: String?
        }
        guard let response = try? JSONDecoder().decode(Response.self, from: json),
              let version = Version(response.tag_name),
              let asset = response.assets.first(where: { $0.name == Self.assetName })
        else { return nil }
        self.version = version
        archive = asset.browser_download_url
        changes = Changelog.changes(in: response.body ?? "")
    }
}
