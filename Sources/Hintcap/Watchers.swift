import AppKit

/// Knows which app was in front, including just before a click changed it.
final class FrontmostAppTracker {
    var onChange: ((NSRunningApplication) -> Void)?
    private var current = NSWorkspace.shared.frontmostApplication?.bundleURL
    private var previous: URL?
    private var changedAt = Date.distantPast

    init() {
        NSWorkspace.shared.notificationCenter.addObserver(
            self, selector: #selector(activated), name: NSWorkspace.didActivateApplicationNotification, object: nil)
    }

    /// A Dock click can activate the app before we get to look at the click.
    var appBeforeClick: URL? { Date.now.timeIntervalSince(changedAt) < 0.7 ? previous : current }

    @objc private func activated(_ notification: Notification) {
        guard let app = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication else { return }
        if app.bundleURL != current {
            previous = current
            current = app.bundleURL
            changedAt = .now
        }
        onChange?(app)
    }
}

/// Reports when Mission Control opens. macOS has no notification for it, so this looks for
/// the strip of desktops that only Mission Control draws.
final class MissionControlWatcher {
    var onOpen: (() -> Void)?
    private(set) var isOpen = false
    private var timer: Timer?
    private var tick = 0

    func start() {
        let timer = Timer(timeInterval: 0.12, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.check() }
        }
        timer.tolerance = 0.03
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    private func check() {
        tick &+= 1
        // Look less often while the Mac is idle, to save power.
        if !isOpen, tick % 4 != 0, UserActivity.idleTime > 2 { return }
        let wasOpen = isOpen
        isOpen = Self.isDesktopStripVisible
        if isOpen, !wasOpen { onOpen?() }
    }

    private static var isDesktopStripVisible: Bool {
        let desktopStripLayer = 14
        let windows = CGWindowListCopyWindowInfo(.optionOnScreenOnly, kCGNullWindowID) as? [[String: Any]] ?? []
        return windows.contains {
            $0[kCGWindowOwnerName as String] as? String == "WindowManager" && $0[kCGWindowLayer as String] as? Int == desktopStripLayer
        }
    }
}

/// Recognizes switching apps through the Dock without accessibility permission,
/// from a click in the Dock's area followed by another app coming to the front.
final class DockSwitchDetector {
    private var clickedAt = Date.distantPast
    private var clickedFarEnd = false
    private var reportedAt = Date.distantPast

    func registerClick(at point: NSPoint) {
        guard let frame = NSScreen.screens.first(where: { NSMouseInRect(point, $0.frame, false) })?.visibleFrame else { return }
        let isDockBelow = point.y < frame.minY
        guard isDockBelow || point.x < frame.minX || point.x > frame.maxX else { return }
        clickedAt = .now
        clickedFarEnd = isDockBelow ? point.x > frame.midX : point.y < frame.midY
    }

    func isSwitch(to app: NSRunningApplication) -> Bool {
        let now = Date.now
        guard now.timeIntervalSince(clickedAt) < 1.5 else { return false }
        clickedAt = .distantPast
        let wasJustLaunched = now.timeIntervalSince(app.launchDate ?? .distantPast) < 5
        // The Trash and folders sit at the far end of the Dock and bring Finder forward.
        let isTrashOrFolder = clickedFarEnd && app.bundleIdentifier == "com.apple.finder"
        guard !wasJustLaunched, !isTrashOrFolder, now.timeIntervalSince(reportedAt) > 20 else { return false }
        reportedAt = now
        return true
    }
}
