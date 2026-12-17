import CoreGraphics

/// Recognizes a window that was dragged into a place that a shortcut would have put it in.
public enum WindowArrangement {
    /// Windows have a small gap around them when macOS tiles them, and nobody drags to the exact point.
    private static let tolerance: CGFloat = 0.04

    /// - Parameters:
    ///   - before: The window's frame when the mouse button went down.
    ///   - after: Its frame after the drag.
    ///   - screen: The usable part of the screen, in the same coordinates.
    public static func tip(before: CGRect, after: CGRect, screen: CGRect) -> String? {
        guard screen.width > 0, screen.height > 0 else { return nil }
        let half = CGSize(width: screen.width / 2, height: screen.height)
        let places = [
            ("fillScreen", screen),
            ("tileHalf", CGRect(origin: screen.origin, size: half)),
            ("tileHalf", CGRect(origin: CGPoint(x: screen.midX, y: screen.minY), size: half)),
        ]
        return places.first { matches(after, $0.1, in: screen) && !matches(before, $0.1, in: screen) }?.0
    }

    private static func matches(_ window: CGRect, _ place: CGRect, in screen: CGRect) -> Bool {
        let x = screen.width * tolerance, y = screen.height * tolerance
        return abs(window.minX - place.minX) <= x && abs(window.maxX - place.maxX) <= x
            && abs(window.minY - place.minY) <= y && abs(window.maxY - place.maxY) <= y
    }
}
