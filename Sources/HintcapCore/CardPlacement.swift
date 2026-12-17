import CoreGraphics

/// What the card belongs to on screen. AppKit coordinates (origin at bottom left).
public enum CardAnchor: Equatable, Sendable {
    /// A button, menu item or Dock icon, so the hint is where the user is looking.
    /// - Parameter isHovered: Leaves room for the tooltip that the app may show itself.
    case element(CGRect, pointer: CGPoint, isHovered: Bool = false)
    /// Hanging from the menu bar below Hintcap's icon, like the system's own volume display.
    /// For hints that come unasked, because it stays clear of what the user is typing.
    case menuBar(iconX: CGFloat?)
    /// Bottom center. For Mission Control, whose top edge holds the desktops.
    case bottom

    /// For when only the pointer's position is known.
    public static func pointer(_ point: CGPoint) -> CardAnchor {
        .element(CGRect(origin: point, size: .zero).insetBy(dx: -12, dy: -12), pointer: point)
    }

    /// The spot that decides which screen the card is on, if there is one.
    public var point: CGPoint? {
        if case .element(_, let pointer, _) = self { pointer } else { nil }
    }
}

/// Where the card goes, by the same rules as the system's popovers: centered on the element and below it,
/// or above it where there is no room.
public struct CardPlacement: Equatable, Sendable {
    public let origin: CGPoint
    public let isBelowAnchor: Bool

    private static let edgeMargin: CGFloat = 12
    private static let gap: CGFloat = 8
    private static let tooltipGap: CGFloat = 30
    private static let restingGap: CGFloat = 24
    /// Clears the name label the Dock shows above an icon.
    private static let dockGap: CGFloat = 44

    public init(anchor: CardAnchor, size: CGSize, visibleFrame frame: CGRect) {
        let centerX: CGFloat
        var y: CGFloat
        switch anchor {
        case .element(let element, let pointer, let isHovered):
            // The middle of a wide element, such as an address bar, can be far from where the user is looking.
            centerX = element.width > size.width ? pointer.x : element.midX
            let below = element.minY - (isHovered ? Self.tooltipGap : Self.gap) - size.height
            isBelowAnchor = below >= frame.minY + Self.edgeMargin
            if isBelowAnchor {
                y = below
            } else if pointer.y < frame.minY {
                y = frame.minY + Self.dockGap
            } else {
                y = element.maxY + Self.gap
            }
            y = min(max(y, frame.minY + Self.edgeMargin), frame.maxY - size.height - Self.edgeMargin)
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
