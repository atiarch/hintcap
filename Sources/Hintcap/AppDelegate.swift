import AppKit
import HintcapCore

/// Wires the watchers, which notice slow paths, to the presenter, which shows the faster one.
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let preferences = Preferences()
    private let library = TipLibrary()
    private lazy var presenter = HintPresenter(preferences: preferences)
    private lazy var inspector = ClickInspector()
    private lazy var statusMenu = StatusMenu(
        library: library,
        preferences: preferences,
        frontmost: frontmost,
        updater: updater,
        showHintNow: { [weak self] in self?.showNextReminder() },
        openWindow: { [weak self] app in self?.window.show(app: app) }
    )
    private lazy var window = MainWindow(
        library: library,
        preferences: preferences,
        updater: updater,
        previewSound: { [weak self] in self?.presenter.playSound() }
    )

    private lazy var updater = Updater(preferences: preferences)
    private let frontmost = FrontmostAppTracker()
    private let missionControl = MissionControlWatcher()
    private let dockSwitch = DockSwitchDetector()
    private var policy = HintPolicy()
    private var reminderTimer: Timer?
    private var reminderIndex = 0

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.mainMenu = MainMenu.make()
        statusMenu.install()
        updater.start()

        NSEvent.addGlobalMonitorForEvents(matching: .leftMouseDown) { [weak self] _ in
            MainActor.assumeIsolated { self?.handleClick(at: NSEvent.mouseLocation) }
        }
        frontmost.onChange = { [weak self] app in
            guard let self else { return }
            library.readMenus(of: app)
            guard dockSwitch.isSwitch(to: app) else { return }
            showSwitchAppHint(at: .click(NSEvent.mouseLocation))
        }
        missionControl.onOpen = { [weak self] in self?.showSwitchAppHint(at: .bottom, repeatGap: HintPolicy.missionControlGap) }
        missionControl.start()
        library.update()

        let interval = preferences.reminderInterval
        let timer = Timer(timeInterval: interval, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.remindIfActive() }
        }
        timer.tolerance = interval / 15
        RunLoop.main.add(timer, forMode: .common)
        reminderTimer = timer

        // Once, to show where Hintcap lives. At every launch it would only be in the way.
        guard !preferences.hasWelcomed else { return }
        Task {
            try? await Task.sleep(for: .seconds(1))   // the icon has no place in the menu bar yet
            if let goal = currentTips.first { presenter.show(Hint(goal, .firstGoal), at: menuBar) }
            preferences.hasWelcomed = true
        }
    }

    private var currentTips: [Tip] { library.catalog.current(learned: skippedTips) }

    /// Tips that are known already or whose gesture is turned off in System Settings.
    private var skippedTips: Set<String> { preferences.learned.union(TrackpadSettings.current.unavailableTips) }

    private var menuBar: CardAnchor { .menuBar(iconX: NSScreen.main.flatMap { statusMenu.iconX(in: $0.frame) }) }

    private func isMuted(_ app: NSRunningApplication?) -> Bool {
        app?.bundleIdentifier.map(preferences.mutedApps.contains) ?? false
    }

    private func showSwitchAppHint(at anchor: CardAnchor, repeatGap: TimeInterval = HintPolicy.repeatGap) {
        guard !isMuted(frontmost.appBeforeClick), let tip = library.catalog["switchApp"],
              policy.shouldShow(tip, learned: preferences.learned, repeatGap: repeatGap) else { return }
        presenter.show(Hint(tip, .shorterWay), at: anchor)
    }

    /// Opening the app again, for example from Spotlight, shows its window.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        window.show()
        return false
    }

    // MARK: Clicks

    private func handleClick(at point: NSPoint) {
        // Picking a window in Mission Control is not a click on that window's controls.
        guard !missionControl.isOpen else { return }
        let app = frontmost.appBeforeClick
        guard !isMuted(app) else { return }
        guard AXIsProcessTrusted() else { return dockSwitch.registerClick(at: point) }
        inspector.inspect(point, classifier: ClickClassifier(catalog: library.catalog), frontmostApp: app?.bundleURL, learned: skippedTips) { [weak self] hint in
            self?.offer(hint, at: point)
        }
    }

    private func offer(_ hint: Hint, at point: NSPoint) {
        let tip = hint.tip
        guard policy.shouldShow(tip, learned: preferences.learned, timesShown: preferences.timesShown(tip)) else { return }
        if HintPolicy.isCounted(tip) { preferences.countShown(tip) }
        // Suggestions open right below address and search fields; don't cover them.
        let opensSuggestions = ["addressBar", "find"].contains(tip.id)
        presenter.show(hint, at: opensSuggestions ? menuBar : .click(point))
    }

    // MARK: Reminders

    private func remindIfActive() {
        // Stay quiet while the user is away or watching a video.
        guard preferences.remindersEnabled, UserActivity.idleTime < 60, !isMuted(frontmost.current) else { return }
        showNextReminder()
    }

    private func showNextReminder() {
        library.update()
        let tips = currentTips
        guard !tips.isEmpty else { return }
        presenter.show(Hint(tips[reminderIndex % tips.count], .reminder), at: menuBar)
        reminderIndex += 1
    }
}
