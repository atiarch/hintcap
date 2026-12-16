import AppKit
import HintcapCore

/// Wires the watchers, which notice slow paths, to the presenter, which shows the faster one.
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let preferences = Preferences()
    private let catalog = TipCatalog(windowCycleKey: SystemShortcuts.windowCycleKey)
    private lazy var presenter = HintPresenter(preferences: preferences)
    private lazy var inspector = ClickInspector(classifier: ClickClassifier(catalog: catalog))
    private lazy var statusMenu = StatusMenu(
        catalog: catalog,
        preferences: preferences,
        showHintNow: { [weak self] in self?.showNextReminder() },
        playSound: { [weak self] in self?.presenter.playSound() }
    )

    private let frontmost = FrontmostAppTracker()
    private let missionControl = MissionControlWatcher()
    private let dockSwitch = DockSwitchDetector()
    private var policy = HintPolicy()
    private var reminderTimer: Timer?
    private var reminderIndex = 0

    func applicationDidFinishLaunching(_ notification: Notification) {
        statusMenu.install()

        NSEvent.addGlobalMonitorForEvents(matching: .leftMouseDown) { [weak self] _ in
            MainActor.assumeIsolated { self?.handleClick(at: NSEvent.mouseLocation) }
        }
        frontmost.onChange = { [weak self] app in
            guard let self, dockSwitch.isSwitch(to: app) else { return }
            showSwitchAppHint()
        }
        missionControl.onOpen = { [weak self] in self?.showSwitchAppHint() }
        missionControl.start()

        let interval = preferences.reminderInterval
        let timer = Timer(timeInterval: interval, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.remindIfActive() }
        }
        timer.tolerance = interval / 15
        RunLoop.main.add(timer, forMode: .common)
        reminderTimer = timer

        if let goal = currentTips.first { presenter.show(Hint(goal, .firstGoal)) }
    }

    private var currentTips: [Tip] { catalog.current(learned: preferences.learned) }

    private func showSwitchAppHint() {
        guard let tip = catalog["switchApp"], !preferences.learned.contains(tip.id) else { return }
        presenter.show(Hint(tip, .shorterWay))
    }

    // MARK: Clicks

    private func handleClick(at point: NSPoint) {
        // Picking a window in Mission Control is not a click on that window's controls.
        guard !missionControl.isOpen else { return }
        guard AXIsProcessTrusted() else { return dockSwitch.registerClick(at: point) }
        inspector.inspect(point, frontmostApp: frontmost.appBeforeClick, learned: preferences.learned) { [weak self] hint in
            self?.offer(hint, at: point)
        }
    }

    private func offer(_ hint: Hint, at point: NSPoint) {
        let tip = hint.tip
        guard policy.shouldShow(tip, learned: preferences.learned, timesShown: preferences.timesShown(tip)) else { return }
        if HintPolicy.isCounted(tip) { preferences.countShown(tip) }
        // Suggestions open right below address and search fields; don't cover them.
        let opensSuggestions = ["addressBar", "find"].contains(tip.id)
        presenter.show(hint, near: opensSuggestions ? nil : point)
    }

    // MARK: Reminders

    private func remindIfActive() {
        // Stay quiet while the user is away or watching a video.
        guard preferences.remindersEnabled, UserActivity.idleTime < 60 else { return }
        showNextReminder()
    }

    private func showNextReminder() {
        let tips = currentTips
        guard !tips.isEmpty else { return }
        presenter.show(Hint(tips[reminderIndex % tips.count], .reminder))
        reminderIndex += 1
    }
}
