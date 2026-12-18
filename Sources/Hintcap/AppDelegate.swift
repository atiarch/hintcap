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
        openWindow: { [weak self] app in self?.window.show(app: app) },
        openWhatsNew: { [weak self] in self?.whatsNew.show() }
    )
    private lazy var window = MainWindow(
        library: library,
        preferences: preferences,
        updater: updater,
        showExample: { [weak self] in self?.showExample() },
        showWhatsNew: { [weak self] in self?.whatsNew.show() }
    )
    private lazy var whatsNew = WhatsNewWindow(preferences: preferences, updater: updater)

    private lazy var updater = Updater(preferences: preferences)
    private let frontmost = FrontmostAppTracker()
    private let missionControl = MissionControlWatcher()
    private let dockSwitch = DockSwitchDetector()
    private let hover = HoverWatcher()
    private let windowDrag = WindowDragWatcher()
    private lazy var keyboard = KeyboardWatcher(frontmost: frontmost)
    /// What the pointer rests on while its hint is shown. Moving away takes the hint away too.
    private var hoveredFrame: CGRect?
    private var policy = HintPolicy()
    private var reminderTimer: Timer?
    private var reminderIndex = 0

    func applicationDidFinishLaunching(_ notification: Notification) {
        ClickAccess.limitWaiting()
        NSApp.mainMenu = MainMenu.make()
        statusMenu.install()
        updater.start()

        NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .leftMouseUp]) { [weak self] event in
            MainActor.assumeIsolated { self?.handleMouse(event) }
        }
        frontmost.onChange = { [weak self] app in
            guard let self else { return }
            library.readMenus(of: app)
            guard dockSwitch.isSwitch(to: app) else { return }
            preferences.habits.recordClick("switchApp")
            guard preferences.clickHintsEnabled else { return }
            showSwitchAppHint(at: .pointer(NSEvent.mouseLocation))
        }
        keyboard.onUse = { [weak self] tip in self?.recordKeyboard(tip) }
        keyboard.start()
        windowDrag.onArrange = { [weak self] tip, point in self?.handleArrangement(tip, at: point) }
        hover.onRest = { [weak self] point in self?.handleRest(at: point) }
        hover.onMove = { [weak self] point in self?.handleMove(to: point) }
        applySettings()
        missionControl.onOpen = { [weak self] in
            guard let self, preferences.missionControlHintsEnabled else { return }
            showSwitchAppHint(at: .bottom, for: .missionControl)
        }
        missionControl.start()
        library.update()

        // Once, to show where Hintcap lives. At every launch it would only be in the way.
        guard !preferences.hasWelcomed else { return }
        preferences.seenVersion = updater.current?.description   // everything is new
        Task {
            try? await Task.sleep(for: .seconds(1))   // the icon has no place in the menu bar yet
            if let goal = currentTips.first { show(Hint(goal, .firstGoal), at: menuBar) }
            preferences.hasWelcomed = true
        }
    }

    // MARK: Settings

    /// Runs again whenever one of the settings it reads changes.
    private func applySettings() {
        let (hoverDelay, interval) = withObservationTracking {
            (preferences.hoverDelay, preferences.reminderInterval)
        } onChange: { [weak self] in
            Task { @MainActor in self?.applySettings() }
        }
        hover.restTime = hoverDelay > 0 ? hoverDelay : nil
        guard interval != reminderTimer?.timeInterval ?? 0 else { return }
        reminderTimer?.invalidate()
        reminderTimer = nil
        guard interval > 0 else { return }
        let timer = Timer(timeInterval: max(interval, 10), repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.remindIfActive() }
        }
        timer.tolerance = interval / 15
        RunLoop.main.add(timer, forMode: .common)
        reminderTimer = timer
    }

    private func showExample() {
        guard let tip = currentTips.first ?? library.catalog["switchApp"] else { return }
        show(Hint(tip, .reminder), at: .pointer(NSEvent.mouseLocation))
    }

    private func recordKeyboard(_ tip: String) {
        guard preferences.learnsFromKeyboard else { return }
        preferences.habits.recordKeyboard(tip)
    }

    // MARK: Showing

    /// Every card goes where the user wants it.
    private func show(_ hint: Hint, at natural: CardAnchor, silently: Bool = false) {
        hoveredFrame = nil
        presenter.show(hint, at: preferences.cardPosition.anchor(natural, iconX: iconX), silently: silently)
    }

    private var currentTips: [Tip] { library.current(for: preferences) }

    private var iconX: CGFloat? { NSScreen.main.flatMap { statusMenu.iconX(in: $0.frame) } }
    private var menuBar: CardAnchor { .menuBar(iconX: iconX) }

    private func isMuted(_ app: NSRunningApplication?) -> Bool {
        app?.bundleIdentifier.map(preferences.mutedApps.contains) ?? false
    }

    private func showSwitchAppHint(at anchor: CardAnchor, for trigger: HintPolicy.Trigger = .click) {
        guard !isMuted(frontmost.appBeforeClick), let tip = library.catalog["switchApp"],
              policy.shouldShow(tip, for: trigger, learned: preferences.known, frequency: preferences.frequency) else { return }
        show(Hint(tip, .shorterWay), at: anchor)
    }

    /// Opening the app again, for example from Spotlight, shows its window.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        window.show()
        return false
    }

    // MARK: Clicks

    private func handleMouse(_ event: NSEvent) {
        let point = NSEvent.mouseLocation
        guard event.type == .leftMouseDown else { return windowDrag.mouseUp(at: point, clickCount: event.clickCount) }
        hover.cancel()
        hoveredFrame = nil
        presenter.moveOn()
        let clickedAt = ContinuousClock.now
        // Picking a window in Mission Control is not a click on that window's controls.
        guard !missionControl.isOpen else { return }
        if preferences.windowHintsEnabled { windowDrag.mouseDown(at: point) }
        let front = frontmost.appBeforeClick
        guard ClickAccess.isGranted else {
            if !isMuted(front) { dockSwitch.registerClick(at: point) }
            return
        }
        inspect(point, in: front) { [weak self] match in
            guard let self else { return }
            log.debug("found \(match.hint.tip.id, privacy: .public) \((ContinuousClock.now - clickedAt) / .milliseconds(1), format: .fixed(precision: 0)) ms after the click")
            let tip = match.hint.tip
            let app = target(of: match, front: front)
            guard !isMuted(app) else { return }
            preferences.habits.recordClick(tip.id, in: HintPolicy.isCounted(tip) ? app?.bundleIdentifier : nil)
            if preferences.clickHintsEnabled { offer(match.hint, at: anchor(for: match, pointer: point)) }
        }
    }

    private func inspect(_ point: NSPoint, in app: NSRunningApplication?, includesMenus: Bool = true, completion: @escaping @MainActor (ClickInspector.Match) -> Void) {
        inspector.inspect(
            point, classifier: ClickClassifier(catalog: library.catalog, unavailable: TrackpadSettings.current.unavailableTips),
            frontmostApp: app?.bundleURL, learned: preferences.known, includesMenus: includesMenus, completion: completion)
    }

    /// The app that a click on the element is for. The Dock and system panels act for the app in front.
    private func target(of match: ClickInspector.Match, front: NSRunningApplication?) -> NSRunningApplication? {
        guard let owner = NSRunningApplication(processIdentifier: match.owner), owner.activationPolicy == .regular else { return front }
        return owner
    }

    private func anchor(for match: ClickInspector.Match, pointer: NSPoint, isHovered: Bool = false) -> CardAnchor {
        if let panel = match.windowPanel, !panel.isEmpty { return .windowPanel(panel) }
        if match.frame.isEmpty { return .pointer(pointer) }
        let opening: CardAnchor.Opening = !isHovered ? .nothing : match.hint.tip.id == "fullScreen" ? .windowPanel : .tooltip
        return .element(match.frame, pointer: pointer, opening: opening)
    }

    private func handleArrangement(_ id: String, at point: NSPoint) {
        guard !isMuted(frontmost.current), let tip = library.catalog[id] else { return }
        preferences.habits.recordClick(id)
        offer(Hint(tip, .shorterWay), at: .pointer(point))
    }

    @discardableResult
    private func offer(_ hint: Hint, at anchor: CardAnchor, for trigger: HintPolicy.Trigger = .click) -> Bool {
        let tip = hint.tip
        guard policy.shouldShow(
            tip, for: trigger, learned: preferences.known, timesShown: preferences.timesShown(tip), frequency: preferences.frequency)
        else { return false }
        if HintPolicy.isCounted(tip) { preferences.countShown(tip) }
        // Suggestions open right below address and search fields; don't cover them.
        let opensSuggestions = ["addressBar", "find"].contains(tip.id)
        show(hint, at: opensSuggestions ? menuBar : anchor, silently: trigger == .hover)
        return true
    }

    // MARK: Before the click

    private func handleRest(at point: NSPoint) {
        let app = frontmost.current
        // A menu shows its shortcuts itself.
        guard !missionControl.isOpen, !isMuted(app), ClickAccess.isGranted else { return }
        inspect(point, in: app, includesMenus: false) { [weak self] match in
            // The answer may come when the pointer has already moved on.
            guard let self, match.frame.contains(NSEvent.mouseLocation), !isMuted(target(of: match, front: app)),
                  offer(match.hint, at: anchor(for: match, pointer: point, isHovered: true), for: .hover) else { return }
            hoveredFrame = match.frame
        }
    }

    private func handleMove(to point: NSPoint) {
        guard let frame = hoveredFrame, !frame.insetBy(dx: -8, dy: -8).contains(point) else { return }
        hoveredFrame = nil
        presenter.hide()
    }

    // MARK: Reminders

    private func remindIfActive() {
        // Stay quiet while the user is away or watching a video.
        guard UserActivity.idleTime < 60, !isMuted(frontmost.current) else { return }
        showNextReminder()
    }

    private func showNextReminder() {
        library.update()
        Task {
            // What the user keeps clicking in the app they are using is worth more than a general tip.
            let commands = await frequentCommands(in: frontmost.current)
            let tips = commands.isEmpty ? currentTips : commands
            guard !tips.isEmpty else { return }
            let tip = tips[reminderIndex % tips.count]
            reminderIndex += 1
            if HintPolicy.isCounted(tip) { preferences.countShown(tip) }
            show(Hint(tip, .reminder), at: menuBar)
        }
    }

    private func frequentCommands(in app: NSRunningApplication?) async -> [Tip] {
        guard let app, let id = app.bundleIdentifier, ClickAccess.isGranted else { return [] }
        let frequent = preferences.habits.frequentCommands(in: id)
        guard !frequent.isEmpty else { return [] }
        // The menus know the command's name, and whether it still has this shortcut.
        let commands = await MenuReader.read(app.processIdentifier)
        let tips = commands.groups.flatMap(\.tips)
        return frequent.compactMap { id in tips.first { $0.id == id } }.map(commands.standalone).filter {
            library.catalog.learnedIDs(for: $0).isDisjoint(with: preferences.known) && preferences.timesShown($0) < preferences.frequency.maxMenuHints
        }
    }
}
