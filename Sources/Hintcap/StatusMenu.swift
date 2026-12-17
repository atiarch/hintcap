import AppKit
import HintcapCore

/// The menu bar icon and its menu: what is being learned, and the few things worth having one click away.
final class StatusMenu: NSObject, NSMenuDelegate {
    private let library: TipLibrary
    private let preferences: Preferences
    private let frontmost: FrontmostAppTracker
    private let updater: Updater
    private let showHintNow: () -> Void
    private let openWindow: (RunningApp?) -> Void
    private let openWhatsNew: () -> Void
    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)

    init(
        library: TipLibrary, preferences: Preferences, frontmost: FrontmostAppTracker, updater: Updater,
        showHintNow: @escaping () -> Void, openWindow: @escaping (RunningApp?) -> Void,
        openWhatsNew: @escaping () -> Void
    ) {
        self.library = library
        self.preferences = preferences
        self.frontmost = frontmost
        self.updater = updater
        self.showHintNow = showHintNow
        self.openWindow = openWindow
        self.openWhatsNew = openWhatsNew
    }

    func install() {
        statusItem.button?.image = NSImage(systemSymbolName: "keyboard", accessibilityDescription: "Hintcap")
        let menu = NSMenu()
        menu.delegate = self
        statusItem.menu = menu
    }

    /// Horizontal center of the icon on the screen that shows `frame`, if it is there.
    func iconX(in frame: CGRect) -> CGFloat? {
        guard let icon = statusItem.button?.window?.frame, icon.midX > frame.minX, icon.midX < frame.maxX else { return nil }
        return icon.midX
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        library.update()
        addUpdateItem(to: menu)
        if !ClickAccess.isGranted {
            let allow = item("menu.allowClickHints", symbol: "cursorarrow.click", #selector(allowClickHints))
            allow.preferredImageVisibility = .visible
            menu.addItem(allow)
            menu.addItem(.separator())
        }

        let learning = library.current(for: preferences)
        menu.addItem(.sectionHeader(title: localized(learning.isEmpty ? "menu.allLearned" : "menu.learning")))
        learning.forEach { menu.addItem(item(for: $0)) }

        menu.addItem(.separator())
        if !learning.isEmpty {
            menu.addItem(item("menu.showNow", symbol: "lightbulb", #selector(showNow)))
        }
        if let app = frontmost.current, let running = RunningApp(app) {
            let shortcuts = item("menu.appShortcuts", symbol: "keyboard", #selector(showAppShortcuts))
            shortcuts.title = String(format: shortcuts.title, running.name)
            shortcuts.representedObject = running
            menu.addItem(shortcuts)
        }
        if let app = frontmost.current, let id = app.bundleIdentifier {
            let mute = item("menu.mute", symbol: "bell.slash", #selector(toggleMuted))
            mute.title = String(format: mute.title, app.localizedName ?? id)
            mute.state = preferences.mutedApps.contains(id) ? .on : .off
            mute.representedObject = id
            menu.addItem(mute)
        }

        menu.addItem(.separator())
        menu.addItem(item("menu.window", symbol: "gearshape", #selector(showWindow), key: ","))
        menu.addItem(.separator())
        let quit = item("menu.quit", symbol: "power", #selector(NSApplication.terminate), key: "q")
        quit.target = NSApp
        menu.addItem(quit)
    }

    private func addUpdateItem(to menu: NSMenu) {
        switch updater.state {
        case .idle, .checking:
            // Once after an update. Later it's in the settings.
            guard let current = updater.current, preferences.seenVersion != current.description else { return }
            menu.addItem(whatsNewItem(current))
        case .available(let release):
            let install = item("menu.installUpdate", symbol: "arrow.down.circle", #selector(installUpdate))
            install.title = String(format: install.title, release.version.description)
            install.preferredImageVisibility = .visible
            menu.addItem(install)
            if !release.changes.isEmpty { menu.addItem(whatsNewItem(release.version)) }
        case .installing:
            menu.addItem(NSMenuItem(title: localized("menu.installingUpdate"), action: nil, keyEquivalent: ""))
        }
        menu.addItem(.separator())
    }

    private func whatsNewItem(_ version: Version) -> NSMenuItem {
        let item = item("menu.whatsNew", symbol: "list.bullet.rectangle", #selector(showWhatsNew))
        item.title = String(format: item.title, version.description)
        return item
    }

    /// macOS decides whether menus show images, and usually hides them. Only items that ask for attention insist.
    private func item(_ title: String, symbol: String, _ action: Selector, key: String = "") -> NSMenuItem {
        let item = NSMenuItem(title: localized(title), action: action, keyEquivalent: key)
        item.image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)
        item.target = self
        return item
    }

    /// Shows the shortcut where every Mac menu has it. What isn't a single key press goes in a badge.
    private func item(for tip: Tip) -> NSMenuItem {
        let item = NSMenuItem(title: tip.title, action: #selector(markLearned), keyEquivalent: "")
        item.target = self
        item.representedObject = tip.id
        item.image = tip.icon
        if let shortcut = tip.keyEquivalent {
            item.allowsAutomaticKeyEquivalentLocalization = false
            item.keyEquivalent = shortcut.key
            item.keyEquivalentModifierMask = shortcut.modifiers
        } else {
            item.badge = NSMenuItemBadge(string: tip.shortcutText)
        }
        return item
    }

    // MARK: Actions

    @objc private func markLearned(_ sender: NSMenuItem) {
        guard let id = sender.representedObject as? String else { return }
        preferences.setLearned([id], true)
    }

    @objc private func toggleMuted(_ sender: NSMenuItem) {
        guard let id = sender.representedObject as? String else { return }
        preferences.mutedApps.formSymmetricDifference([id])
    }

    @objc private func allowClickHints() { ClickAccess.request() }
    @objc private func showNow() { showHintNow() }
    @objc private func showWindow() { openWindow(nil) }
    @objc private func showAppShortcuts(_ sender: NSMenuItem) { openWindow(sender.representedObject as? RunningApp) }
    @objc private func showWhatsNew() { openWhatsNew() }
    @objc private func installUpdate() { Task { await updater.install() } }
}

private extension Tip {
    /// The shortcut in the form AppKit draws in menus, if it is modifiers plus exactly one key.
    var keyEquivalent: (key: String, modifiers: NSEvent.ModifierFlags)? {
        var modifiers: NSEvent.ModifierFlags = []
        var pressed: String?
        for key in keys {
            let value: String
            switch key {
            case .command: modifiers.insert(.command); continue
            case .option: modifiers.insert(.option); continue
            case .control: modifiers.insert(.control); continue
            case .shift: modifiers.insert(.shift); continue
            case .fn: modifiers.insert(.function); continue
            case .tab: value = "\t"
            case .delete: value = "\u{8}"
            case .enter: value = "\r"
            case .escape: value = "\u{1B}"
            case .space: value = " "
            case .left: value = "\u{F702}"
            case .right: value = "\u{F703}"
            case .up: value = "\u{F700}"
            case .down: value = "\u{F701}"
            // An uppercase letter would add ⇧ by itself.
            case .character(let character) where character.count == 1: value = character.lowercased()
            case .character, .gesture, .volume, .microphone: return nil
            }
            guard pressed == nil else { return nil }
            pressed = value
        }
        return pressed.map { ($0, modifiers) }
    }
}
