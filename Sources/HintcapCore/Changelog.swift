import Foundation

/// What changed in each version, read from CHANGELOG.md.
public struct Changelog: Equatable, Sendable {
    public struct Entry: Equatable, Identifiable, Sendable {
        public let version: Version
        public let date: Date?
        public let changes: [String]

        public var id: String { version.description }

        public init(version: Version, date: Date? = nil, changes: [String]) {
            self.version = version
            self.date = date
            self.changes = changes
        }
    }

    /// The newest version first, as in the file.
    public let entries: [Entry]

    /// Expects a "## 1.2.3 - 2026-12-31" heading for each version, with a list below it.
    public init(markdown: String) {
        entries = markdown.components(separatedBy: "\n## ").dropFirst().compactMap { section in
            let heading = section.prefix { $0 != "\n" }.split(separator: " ")
            guard let version = heading.first.flatMap({ Version(String($0)) }) else { return nil }
            let date = heading.last.flatMap { try? Date(String($0), strategy: .iso8601.year().month().day()) }
            return Entry(version: version, date: date, changes: Self.changes(in: section))
        }
    }

    /// The items of a Markdown list. An item may continue on the next lines.
    public static func changes(in markdown: String) -> [String] {
        var changes: [String] = []
        for line in markdown.split(whereSeparator: \.isNewline) {
            if line.hasPrefix("- ") {
                changes.append(String(line.dropFirst(2)))
            } else if line.hasPrefix("  "), !changes.isEmpty {
                changes[changes.count - 1] += " " + line.drop { $0 == " " }
            }
        }
        return changes
    }
}
