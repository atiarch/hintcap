import AppKit
import HintcapCore

/// Reports when the pointer comes to rest, as it does before a click that takes a moment of aiming.
///
/// Receiving every movement would wake the app over a hundred times a second. So it only waits for the
/// first one, and then looks where the pointer is a few times a second until it rests.
final class HoverWatcher {
    private static let interval: TimeInterval = 0.1
    /// A finger on the trackpad is never perfectly still.
    private static let jitter: CGFloat = 4

    var onRest: ((NSPoint) -> Void)?
    var onMove: ((NSPoint) -> Void)?
    private var monitor: Any?
    private var timer: Timer?
    private var position = NSPoint.zero
    private var restingChecks = 0

    /// How long the pointer must be still. Nil turns the watcher off, and then it costs nothing.
    var restTime: TimeInterval? {
        didSet {
            guard restTime != oldValue else { return }
            stop()
            if restTime != nil { waitForMovement() }
        }
    }

    /// Waits for the pointer to move again, because it is no longer about to click.
    func cancel() {
        guard restTime != nil else { return }
        stop()
        position = NSEvent.mouseLocation
        waitForMovement()
    }

    private func stop() {
        timer?.invalidate()
        timer = nil
        monitor.map(NSEvent.removeMonitor)
        monitor = nil
    }

    private func waitForMovement() {
        monitor = NSEvent.addGlobalMonitorForEvents(matching: .mouseMoved) { [weak self] _ in
            MainActor.assumeIsolated { self?.startedMoving() }
        }
    }

    private func startedMoving() {
        guard monitor != nil, hasMoved else { return }
        stop()
        restingChecks = 0
        let timer = Timer(timeInterval: Self.interval, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.check() }
        }
        timer.tolerance = Self.interval / 5
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    private var hasMoved: Bool {
        let location = NSEvent.mouseLocation
        return hypot(location.x - position.x, location.y - position.y) > Self.jitter
    }

    private func check() {
        if hasMoved {
            position = NSEvent.mouseLocation
            restingChecks = 0
            onMove?(position)
            return
        }
        restingChecks += 1
        guard let restTime, Double(restingChecks) * Self.interval >= restTime - Self.interval / 2 else { return }
        stop()
        waitForMovement()
        onRest?(position)
    }
}

/// Notices when a window is dragged or double-clicked into a place that has a shortcut.
///
/// Asks the window server, so it needs no permission.
final class WindowDragWatcher {
    private static let minimumDistance: CGFloat = 30
    /// macOS moves the window into place after the mouse button is released. That takes a moment.
    private static let checkInterval: Duration = .milliseconds(120)
    private static let checks = 5

    var onArrange: ((_ tip: String, NSPoint) -> Void)?
    private var start: (point: NSPoint, window: Task<(id: CGWindowID, frame: CGRect)?, Never>)?

    func mouseDown(at point: NSPoint) {
        start = (point, Task { await Self.window(at: point.flipped) })
    }

    func mouseUp(at point: NSPoint, clickCount: Int) {
        guard let start else { return }
        self.start = nil
        guard clickCount == 2 || hypot(point.x - start.point.x, point.y - start.point.y) > Self.minimumDistance,
              let screen = NSScreen.screens.first(where: { NSMouseInRect(point, $0.frame, false) })?.visibleFrame else { return }
        Task {
            guard let window = await start.window.value else { return }
            var last: CGRect?
            for _ in 0..<Self.checks {
                try? await Task.sleep(for: Self.checkInterval)
                guard let frame = Self.frame(of: window.id) else { return }
                // Still moving, it may pass through a place where it won't stay.
                if frame == last, let tip = WindowArrangement.tip(before: window.frame, after: frame, screen: screen.flipped) {
                    return onArrange?(tip, point) ?? ()
                }
                last = frame
            }
        }
    }

    /// The frontmost ordinary window at a point.
    @concurrent private static func window(at point: CGPoint) async -> (id: CGWindowID, frame: CGRect)? {
        let windows = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[CFString: Any]] ?? []
        for window in windows where window[kCGWindowLayer] as? Int == 0 {
            guard let id = window[kCGWindowNumber] as? CGWindowID, let frame = frame(window), frame.contains(point) else { continue }
            return (id, frame)
        }
        return nil
    }

    private static func frame(of id: CGWindowID) -> CGRect? {
        (CGWindowListCopyWindowInfo([.optionIncludingWindow], id) as? [[CFString: Any]])?.first.flatMap(frame)
    }

    private nonisolated static func frame(_ window: [CFString: Any]) -> CGRect? {
        (window[kCGWindowBounds] as? NSDictionary).flatMap { CGRect(dictionaryRepresentation: $0) }
    }
}

/// Between AppKit's coordinates, which start at the bottom left of the main screen, and the window server's.
private extension CGPoint {
    var flipped: CGPoint { CGPoint(x: x, y: (NSScreen.screens.first?.frame.height ?? 0) - y) }
}

private extension CGRect {
    var flipped: CGRect { CGRect(x: minX, y: (NSScreen.screens.first?.frame.height ?? 0) - maxY, width: width, height: height) }
}
