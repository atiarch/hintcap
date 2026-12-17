import CoreGraphics

/// What the card belongs to on screen. AppKit coordinates (origin at bottom left).
public enum CardAnchor: Equatable, Sendable {
    /// A button, menu item or Dock icon, so the hint is where the user is looking.
    case element(CGRect, pointer: CGPoint, opening: Opening = .nothing)
    /// The panel that macOS opens at a window's full-screen button. Its options count as one element,
    /// so that the card stays in place while the pointer moves between them.
    case windowPanel(CGRect)
    /// Hanging from the menu bar below Hintcap's icon, like the system's own volume display.
    /// For hints that come unasked, because it stays clear of what the user is typing.
    case menuBar(iconX: CGFloat?)
    /// Bottom center. For Mission Control, whose top edge holds the desktops.
    case bottom

    /// What may open below an element while the pointer rests on it.
    public enum Opening: Sendable {
        case nothing, tooltip, windowPanel

        var height: CGFloat {
            switch self {
            case .nothing: 0
            case .tooltip: 22
            case .windowPanel: 218
            }
        }
    }

    /// For when only the pointer's position is known.
    public static func pointer(_ point: CGPoint) -> CardAnchor {
        .element(CGRect(origin: point, size: .zero).insetBy(dx: -12, dy: -12), pointer: point)
    }

    /// The spot that decides which screen the card is on, if there is one.
    public var point: CGPoint? {
        switch self {
        case .element(_, let pointer, _): pointer
        case .windowPanel(let panel): CGPoint(x: panel.midX, y: panel.midY)
        case .menuBar, .bottom: nil
        }
    }
}

/// Where the card goes: centered on the element and above it, or below it where there is no room.
/// Tooltips, menus and popovers open below, so above is where the card is out of their way.
public struct CardPlacement: Equatable, Sendable {
    public let origin: CGPoint
    public let isBelowAnchor: Bool

    private static let edgeMargin: CGFloat = 12
    private static let gap: CGFloat = 8
    private static let restingGap: CGFloat = 24
    /// Clears the name label the Dock shows above an icon.
    private static let dockGap: CGFloat = 44

    public init(anchor: CardAnchor, size: CGSize, visibleFrame frame: CGRect) {
        let centerX: CGFloat
        var y: CGFloat
        switch anchor {
        case .element(let element, let pointer, let opening):
            // The middle of a wide element, such as an address bar, can be far from where the user is looking.
            centerX = element.width > size.width ? pointer.x : element.midX
            let above = pointer.y < frame.minY ? frame.minY + Self.dockGap : element.maxY + Self.gap
            isBelowAnchor = above + size.height > frame.maxY - Self.edgeMargin
            y = isBelowAnchor ? element.minY - opening.height - Self.gap - size.height : above
            y = min(max(y, frame.minY + Self.edgeMargin), frame.maxY - size.height - Self.edgeMargin)
        case .windowPanel(let panel):
            centerX = panel.midX
            isBelowAnchor = panel.minY - Self.gap - size.height >= frame.minY + Self.edgeMargin
            y = isBelowAnchor ? panel.minY - Self.gap - size.height : panel.maxY + Self.gap
        case .menuBar(let iconX):
            centerX = iconX ?? frame.maxX
            y = frame.maxY - size.height - Self.gap
            isBelowAnchor = true
        case .bottom:
            centerX = frame.midX
            y = frame.minY + Self.restingGap
            isBelowAnchor = false
        }
        let x = min(max(centerX - size.width / 2, frame.minX + Self.edgeMargin), frame.maxX - size.width - Self.edgeMargin)
        origin = CGPoint(x: x.rounded(), y: y.rounded())
    }
}
