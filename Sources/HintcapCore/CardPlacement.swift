import CoreGraphics

/// Where the card goes: next to a click, otherwise bottom center. AppKit coordinates (origin at bottom left).
public struct CardPlacement: Equatable, Sendable {
    public let origin: CGPoint
    /// Horizontal position of the click within the card, 0...1. The card grows out of this point.
    public let anchorX: CGFloat
    public let growsDownward: Bool

    private static let edgeMargin: CGFloat = 12
    private static let clickGap: CGFloat = 28
    private static let restingGap: CGFloat = 24
    /// Clears the name label the Dock shows above an icon.
    private static let dockGap: CGFloat = 48

    public init(click: CGPoint?, size: CGSize, visibleFrame frame: CGRect) {
        guard let click else {
            origin = CGPoint(x: frame.midX - size.width / 2, y: frame.minY + Self.restingGap)
            anchorX = 0.5
            growsDownward = false
            return
        }
        var y = click.y < frame.midY ? click.y + Self.clickGap : click.y - Self.clickGap - size.height
        if click.y < frame.minY { y = frame.minY + Self.dockGap }
        let x = click.x - size.width / 2
        origin = CGPoint(
            x: min(max(x, frame.minX + Self.edgeMargin), frame.maxX - size.width - Self.edgeMargin),
            y: min(max(y, frame.minY + Self.edgeMargin), frame.maxY - size.height - Self.edgeMargin)
        )
        anchorX = min(max((click.x - origin.x) / size.width, 0), 1)
        growsDownward = click.y > origin.y
    }
}
