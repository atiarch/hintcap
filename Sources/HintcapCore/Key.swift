/// One part of a shortcut or gesture, in the order the user performs it.
public enum Key: Hashable, Sendable {
    case command, option, control, shift, fn
    case tab, delete, enter, escape, space
    case left, right, up, down
    case volume, microphone
    case character(String)
    /// A step done with the trackpad or mouse. The value is a localization key.
    case gesture(String)

    /// Stable, language-independent name used in identifiers.
    public var token: String {
        switch self {
        case .character(let value): value
        case .gesture(let name): name
        default: String(describing: self)
        }
    }
}
