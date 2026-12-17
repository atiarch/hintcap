import AppKit

/// Knows which app was in front, including just before a click changed it.
final class FrontmostAppTracker {
    var onChange: ((NSRunningApplication) -> Void)?
    /// Called with the app that was in front before.
    var onSwitch: ((NSRunningApplication?) -> Void)?
    private(set) var current = NSWorkspace.shared.frontmostApplication
    private var previous: NSRunningApplication?
    private var changedAt = Date.distantPast

    init() {
        NSWorkspace.shared.notificationCenter.addObserver(
            self, selector: #selector(activated), name: NSWorkspace.didActivateApplicationNotification, object: nil)
    }

    /// A Dock click can activate the app before we get to look at the click.
    var appBeforeClick: NSRunningApplication? { Date.now.timeIntervalSince(changedAt) < 0.7 ? previous : current }

    /// True also right after the app was hidden or quit, when another one has already taken its place.
    func isOrWasInFront(_ app: NSRunningApplication) -> Bool { app == current || app == appBeforeClick }

    @objc private func activated(_ notification: Notification) {
        guard let app = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication,
              app != .current else { return }
        if app != current {
            previous = current
            current = app
            changedAt = .now
            onSwitch?(previous)
        }
        onChange?(app)
    }
}

/// Reports when Mission Control opens, without polling.
///
/// macOS hides `.transient` windows in Mission Control but keeps `.managed` ones on screen, while
/// App Exposé hides both. So two tiny, practically invisible windows tell the cases apart, and AppKit
/// notifies us when their visibility changes.
final class MissionControlWatcher: NSObject {
    var onOpen: (() -> Void)?
    private(set) var isOpen = false
    private let transient = MissionControlWatcher.makeSentinel(.transient)
    private let managed = MissionControlWatcher.makeSentinel(.managed)
    private var update: Task<Void, Never>?

    func start() {
        let center = NotificationCenter.default
        for window in [transient, managed] {
            center.addObserver(self, selector: #selector(visibilityChanged), name: NSWindow.didChangeOcclusionStateNotification, object: window)
        }
        center.addObserver(self, selector: #selector(placeSentinels), name: NSApplication.didChangeScreenParametersNotification, object: nil)
        placeSentinels()
    }

    @objc private func placeSentinels() {
        guard let corner = NSScreen.screens.first?.frame.origin else { return }
        for (index, window) in [transient, managed].enumerated() {
            window.setFrameOrigin(CGPoint(x: corner.x + CGFloat(index) * window.frame.width, y: corner.y))
            window.orderFrontRegardless()
        }
    }

    @objc private func visibilityChanged() {
        // The two windows report one after the other, so wait for both before deciding.
        update?.cancel()
        update = Task {
            try? await Task.sleep(for: .milliseconds(40))
            guard !Task.isCancelled else { return }
            let wasOpen = isOpen
            isOpen = managed.occlusionState.contains(.visible) && !transient.occlusionState.contains(.visible)
            if isOpen, !wasOpen { onOpen?() }
        }
    }

    private static func makeSentinel(_ behavior: NSWindow.CollectionBehavior) -> NSPanel {
        let panel = NSPanel(
            contentRect: CGRect(x: 0, y: 0, width: 2, height: 2),
            styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.isOpaque = false
        panel.backgroundColor = NSColor(white: 0.5, alpha: 0.02)   // fully clear windows may not count as visible
        panel.hasShadow = false
        panel.level = .statusBar
        panel.ignoresMouseEvents = true
        panel.hidesOnDeactivate = false
        panel.collectionBehavior = [behavior, .canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        panel.setAccessibilityElement(false)
        return panel
    }
}

/// Recognizes switching apps through the Dock without accessibility permission,
/// from a click in the Dock's area followed by another app coming to the front.
final class DockSwitchDetector {
    private var clickedAt = Date.distantPast
    private var clickedFarEnd = false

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
        return !wasJustLaunched && !isTrashOrFolder
    }
}
