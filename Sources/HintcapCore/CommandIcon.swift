/// Where to get the icon macOS has for a command. Hintcap has no icons of its own.
public enum CommandIcon: Hashable, Sendable {
    /// AppKit gives menu items with a standard command, such as "copy:", their icon.
    case command(String)
    /// The symbol that the app's own menu uses.
    case symbol(String)
}

enum CommandName {
    /// "Select All" and "SelectAll" become "selectAll:", the way commands are named.
    static func derived(from name: String) -> String? {
        let words = name.split { !$0.isLetter }
        guard let first = words.first else { return nil }
        return first.prefix(1).lowercased() + first.dropFirst()
            + words.dropFirst().map { $0.prefix(1).uppercased() + $0.dropFirst() }.joined() + ":"
    }
}

/// AppKit's names for common menu items, to recognize a command by its title in any language.
public struct CommandTitles: Sendable {
    private let commands: [String: String]

    /// - Parameter translations: From English to the user's language, as in AppKit's string tables.
    public init(_ translations: [String: String] = [:]) {
        commands = Dictionary(translations.compactMap { english, title in
            guard !title.contains("%"), let command = CommandName.derived(from: english) else { return nil }
            return (AppCommands.normalized(title), command)
        }) { min($0, $1) }
    }

    func command(titled title: String) -> String? { commands[AppCommands.normalized(title)] }
}
