import Foundation

/// Recognizes shortcuts by what they do, since Hintcap never looks at what is typed.
/// It only knows how long before the event there was any click, key press or change of modifier keys.
/// A negative time means after the event.
public struct KeyboardUse: Sendable {
    public enum Event: Sendable {
        /// - Parameter previousIsGone: The app before it quit or was hidden, so macOS picked this one.
        case switchedApp(previousIsGone: Bool)
        /// - Parameter wasInFront: Otherwise the other apps were hidden.
        case hidApp(wasInFront: Bool)
        case quitFrontmostApp
        case openedApp
    }

    public let sinceClick: TimeInterval
    public let sinceKey: TimeInterval
    public let sinceModifier: TimeInterval

    public init(sinceClick: TimeInterval, sinceKey: TimeInterval, sinceModifier: TimeInterval) {
        self.sinceClick = sinceClick
        self.sinceKey = sinceKey
        self.sinceModifier = sinceModifier
    }

    /// The tip the user must have used for this to happen. Nil when in doubt.
    public func tip(for event: Event) -> String? {
        switch event {
        case .switchedApp(let previousIsGone):
            // ⌘ ⇥ takes effect when ⌘ is released.
            !previousIsGone && sinceModifier < 0.6 && sinceKey < 10 && sinceClick > 1 && sinceClick > sinceKey ? "switchApp" : nil
        case .hidApp(let wasInFront):
            sinceKey < 1 && sinceClick > 1.5 ? (wasInFront ? "hideApp" : "hideOthers") : nil
        case .quitFrontmostApp:
            sinceKey < 2 && sinceClick > 2.5 ? "quit" : nil
        case .openedApp:
            sinceKey < 2 && sinceClick > 3 ? "spotlight" : nil
        }
    }
}
