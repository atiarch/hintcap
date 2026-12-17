/// The menu items in an app's compiled nib file, where Apple's apps keep their icons and commands.
///
/// The accessibility API identifies such items as "_NS:12", and 12 is the item's position in this file.
/// The format isn't documented, so anything unexpected means the file can't be used.
public struct MenuNib: Sendable {
    struct Item: Sendable {
        var symbol: String?
        var command: String?
        var key = ""
    }

    let items: [Int: Item]

    public init?(_ bytes: [UInt8]) {
        do { items = try Archive(bytes).menuItems() } catch { return nil }
    }

    static func position(_ identifier: String) -> Int? {
        identifier.hasPrefix("_NS:") ? Int(identifier.dropFirst(4)) : nil
    }

    /// The item at the position that `item` names, unless its key shows that it is another one.
    func item(matching item: MenuItem) -> Item? {
        guard let position = Self.position(item.identifier), let found = items[position] else { return nil }
        // Only letters are the same on every keyboard.
        if let shown = item.character?.lowercased(), shown.isLatinLetter, found.key.lowercased().isLatinLetter, shown != found.key.lowercased() {
            return nil
        }
        return found
    }

    /// Objects, and the key-value pairs they own, each in one long table.
    private struct Archive {
        enum Failure: Error { case invalid }
        enum Value { case reference(Int), text(String), other }
        struct Object { let className: String; let values: [String: Value] }

        private let objects: [Object]

        init(_ bytes: [UInt8]) throws {
            var reader = Reader(bytes: bytes)
            guard try reader.text(10) == "NIBArchive" else { throw Failure.invalid }
            let header = try (0..<10).map { _ in try reader.integer() }
            func table<T>(_ count: Int, at offset: Int, _ read: (inout Reader) throws -> T) throws -> [T] {
                // Every entry takes at least one byte.
                guard count <= bytes.count, offset <= bytes.count else { throw Failure.invalid }
                var reader = Reader(bytes: bytes, position: offset)
                return try (0..<count).map { _ in try read(&reader) }
            }
            let keys = try table(header[4], at: header[5]) { try $0.text($0.compactInteger()) }
            let values = try table(header[6], at: header[7]) { reader in
                let key = try reader.compactInteger()
                guard keys.indices.contains(key) else { throw Failure.invalid }
                return (keys[key], try reader.value())
            }
            let classNames = try table(header[8], at: header[9]) { reader in
                let length = try reader.compactInteger()
                try reader.skip(4 * reader.compactInteger())
                return try reader.text(length)
            }
            objects = try table(header[2], at: header[3]) { reader in
                let name = try reader.compactInteger(), first = try reader.compactInteger(), count = try reader.compactInteger()
                guard classNames.indices.contains(name), first + count <= values.count else { throw Failure.invalid }
                return Object(className: classNames[name], values: Dictionary(values[first..<first + count]) { first, _ in first })
            }
        }

        func menuItems() throws -> [Int: Item] {
            var items: [Int: Item] = [:]
            for (index, object) in objects.enumerated() where object.className == "NSMenuItem" {
                let image = self.object(object.values["NSImage"]) ?? self.object(object.values["NSActionImage"])
                items[index] = Item(symbol: text(image?.values["NSResourceName"]), key: text(object.values["NSKeyEquiv"]) ?? "")
            }
            for object in objects where object.className == "NSNibControlConnector" {
                if case .reference(let source) = object.values["NSSource"] { items[source]?.command = text(object.values["NSLabel"]) }
            }
            guard !items.isEmpty else { throw Failure.invalid }
            return items
        }

        private func object(_ value: Value?) -> Object? {
            guard case .reference(let index) = value, objects.indices.contains(index) else { return nil }
            return objects[index]
        }

        private func text(_ value: Value?) -> String? {
            if case .text(let text) = value { return text }
            guard let string = object(value), case .text(let text) = string.values["NS.bytes"] else { return nil }
            return text
        }
    }

    private struct Reader {
        let bytes: [UInt8]
        var position = 0

        mutating func skip(_ count: Int) throws {
            guard count >= 0, count <= bytes.count - position else { throw Archive.Failure.invalid }
            position += count
        }

        private mutating func take(_ count: Int) throws -> ArraySlice<UInt8> {
            let start = position
            try skip(count)
            return bytes[start..<position]
        }

        mutating func integer() throws -> Int { try take(4).reversed().reduce(0) { $0 << 8 | Int($1) } }

        /// Seven bits per byte, lowest first. The last byte has its high bit set.
        mutating func compactInteger() throws -> Int {
            var result = 0
            for shift in stride(from: 0, to: 35, by: 7) {
                let byte = try take(1).first!
                result |= Int(byte & 0x7F) << shift
                if byte & 0x80 != 0 { return result }
            }
            throw Archive.Failure.invalid
        }

        mutating func text(_ count: Int) throws -> String {
            String(decoding: try take(count).prefix { $0 != 0 }, as: UTF8.self)
        }

        mutating func value() throws -> Archive.Value {
            switch try take(1).first! {
            case 0: try skip(1)
            case 1: try skip(2)
            case 2, 6: try skip(4)
            case 3, 7: try skip(8)
            case 4, 5, 9: break
            case 8: return .text(try text(compactInteger()))
            case 10: return .reference(try integer())
            default: throw Archive.Failure.invalid
            }
            return .other
        }
    }
}

private extension String {
    var isLatinLetter: Bool { count == 1 && first!.isASCII && first!.isLetter }
}
