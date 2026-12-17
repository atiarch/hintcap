import CoreGraphics

/// What the card belongs to on screen. AppKit coordinates (origin at bottom left).
public enum CardAnchor: Equatable, Sendable {
    /// Next to a click, so the hint is where the user is looking.
    case click(CGPoint)
    /// Hanging from the menu bar below Hintcap's icon, like the system's own volume display.
    /// For hints that come unasked, because it stays clear of what the user is typing.
    case menuBar(iconX: CGFloat?)
    /// Bottom center. For Mission Control, whose top edge holds the desktops.
    case bottom
}

/// Where the card goes and which way it grows.
public struct CardPlacement: Equatable, Sendable {
    public let origin: CGPoint
    /// Horizontal position of the anchor within the card, 0...1. The card grows out of this point.
    public let anchorX: CGFloat
    public let growsDownward: Bool

    private static let edgeMargin: CGFloat = 12
    private static let clickGap: CGFloat = 28
    private static let restingGap: CGFloat = 24
    private static let menuBarGap: CGFloat = 8
    /// Clears the name label the Dock shows above an icon.
    private static let dockGap: CGFloat = 48

    public init(anchor: CardAnchor, size: CGSize, visibleFrame frame: CGRect) {
        let target: CGPoint   // the point the card belongs to; only x is used for growing
        var y: CGFloat
        switch anchor {
        case .click(let click):
            target = click
            y = click.y < frame.midY ? click.y + Self.clickGap : click.y - Self.clickGap - size.height
            if click.y < frame.minY { y = frame.minY + Self.dockGap }
            y = min(max(y, frame.minY + Self.edgeMargin), frame.maxY - size.height - Self.edgeMargin)
            growsDownward = click.y > y
        case .menuBar(let iconX):
            target = CGPoint(x: iconX ?? frame.maxX, y: frame.maxY)
            y = frame.maxY - size.height - Self.menuBarGap
            growsDownward = true
        case .bottom:
            target = CGPoint(x: frame.midX, y: frame.minY)
            y = frame.minY + Self.restingGap
            growsDownward = false
        }
        let x = min(max(target.x - size.width / 2, frame.minX + Self.edgeMargin), frame.maxX - size.width - Self.edgeMargin)
        origin = CGPoint(x: x, y: y)
        anchorX = min(max((target.x - x) / size.width, 0), 1)
    }
}
