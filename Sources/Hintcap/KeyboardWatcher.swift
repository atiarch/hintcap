import AppKit
import HintcapCore

/// Notices when the user does something by keyboard, from what happens to their apps and when the keyboard was last used.
final class KeyboardWatcher: NSObject {
    var onUse: ((_ tip: String) -> Void)?
    private let frontmost: FrontmostAppTracker
    private var lastHidden = Date.distantPast

    init(frontmost: FrontmostAppTracker) { self.frontmost = frontmost }

    func start() {
        let center = NSWorkspace.shared.notificationCenter
        center.addObserver(self, selector: #selector(hid), name: NSWorkspace.didHideApplicationNotification, object: nil)
        center.addObserver(self, selector: #selector(quit), name: NSWorkspace.didTerminateApplicationNotification, object: nil)
        center.addObserver(self, selector: #selector(opened), name: NSWorkspace.didLaunchApplicationNotification, object: nil)
        frontmost.onSwitch = { [weak self] previous in self?.switched(from: previous) }
    }

    private func switched(from previous: NSRunningApplication?) {
        Task {
            let use = await UserActivity.keyboardUse()
            // Asked only now, because the previous app may be hidden or quit just after the switch.
            report(.switchedApp(previousIsGone: previous.map { $0.isTerminated || $0.isHidden } ?? true), use)
        }
    }

    @objc private func hid(_ notification: Notification) {
        guard let app = app(in: notification) else { return }
        // Hiding the others hides several at once.
        guard Date.now.timeIntervalSince(lastHidden) > 1 else { return }
        lastHidden = .now
        report(.hidApp(wasInFront: frontmost.isOrWasInFront(app)))
    }

    @objc private func quit(_ notification: Notification) {
        guard let app = app(in: notification), frontmost.isOrWasInFront(app) else { return }
        report(.quitFrontmostApp)
    }

    @objc private func opened(_ notification: Notification) {
        guard app(in: notification) != nil else { return }
        report(.openedApp)
    }

    private func app(in notification: Notification) -> NSRunningApplication? {
        let app = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
        return app?.activationPolicy == .regular ? app : nil
    }

    private func report(_ event: KeyboardUse.Event) {
        Task { report(event, await UserActivity.keyboardUse()) }
    }

    private func report(_ event: KeyboardUse.Event, _ use: KeyboardUse) {
        guard let tip = use.tip(for: event) else { return }
        log.info("by keyboard: \(tip, privacy: .public)")
        onUse?(tip)
    }
}
