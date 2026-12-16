import AppKit
import HintcapCore
import ServiceManagement

final class StatusMenu: NSObject, NSMenuDelegate {
    private let catalog: TipCatalog
    private let preferences: Preferences
    private let showHintNow: () -> Void
    private let playSound: () -> Void
    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)

    init(catalog: TipCatalog, preferences: Preferences, showHintNow: @escaping () -> Void, playSound: @escaping () -> Void) {
        self.catalog = catalog
        self.preferences = preferences
        self.showHintNow = showHintNow
        self.playSound = playSound
    }

    func install() {
        statusItem.button?.image = NSImage(systemSymbolName: "keyboard", accessibilityDescription: localized("menu.accessibility"))
        let menu = NSMenu()
        menu.delegate = self
        statusItem.menu = menu
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        let learning = catalog.current(learned: preferences.learned)
        menu.addItem(.sectionHeader(title: localized(learning.isEmpty ? "menu.allLearned" : "menu.learning")))
        learning.forEach { menu.addItem(item(for: $0)) }

        menu.addItem(.separator())
        menu.addItem(.sectionHeader(title: localized("menu.allTips")))
        for group in catalog.groups {
            let groupItem = NSMenuItem(title: localized("group.\(group.id)"), action: nil, keyEquivalent: "")
            let submenu = NSMenu()
            group.tips.forEach { submenu.addItem(item(for: $0)) }
            groupItem.submenu = submenu
            menu.addItem(groupItem)
        }

        menu.addItem(.separator())
        menu.addItem(item("menu.showNow", #selector(showNow)))
        menu.addItem(item("menu.sound", #selector(toggleSound), isOn: preferences.soundEnabled))
        menu.addItem(item("menu.reminders", #selector(toggleReminders), isOn: preferences.remindersEnabled))
        menu.addItem(item("menu.clickHints", #selector(manageClickHints), isOn: AXIsProcessTrusted()))
        menu.addItem(item("menu.openAtLogin", #selector(toggleOpenAtLogin), isOn: SMAppService.mainApp.status == .enabled))

        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: localized("menu.quit"), action: #selector(NSApplication.terminate), keyEquivalent: ""))
    }

    private func item(_ key: String, _ action: Selector, isOn: Bool = false) -> NSMenuItem {
        let item = NSMenuItem(title: localized(key), action: action, keyEquivalent: "")
        item.target = self
        item.state = isOn ? .on : .off
        return item
    }

    private func item(for tip: Tip) -> NSMenuItem {
        let keys = tip.keys.map(\.menuText).joined(separator: " ")
        let item = NSMenuItem(title: "\(keys)   \(tip.title)", action: #selector(toggleLearned), keyEquivalent: "")
        item.target = self
        item.representedObject = tip.id
        item.state = preferences.learned.contains(tip.id) ? .on : .off
        return item
    }

    // MARK: Actions

    @objc private func showNow() { showHintNow() }

    @objc private func toggleLearned(_ sender: NSMenuItem) {
        guard let id = sender.representedObject as? String else { return }
        preferences.learned.formSymmetricDifference([id])
    }

    @objc private func toggleSound() {
        preferences.soundEnabled.toggle()
        playSound()   // a preview when turned on, silent when turned off
    }

    @objc private func toggleReminders() { preferences.remindersEnabled.toggle() }

    /// Only the user can grant or revoke accessibility access, in System Settings.
    @objc private func manageClickHints() {
        if !AXIsProcessTrusted() {
            let prompt = "AXTrustedCheckOptionPrompt"   // kAXTrustedCheckOptionPrompt is not concurrency-safe
            _ = AXIsProcessTrustedWithOptions([prompt: true] as CFDictionary)
        }
        if let pane = URL(string: "x-apple.systempreferences:com.apple.settings.PrivacySecurity.extension?Privacy_Accessibility") {
            NSWorkspace.shared.open(pane)
        }
    }

    @objc private func toggleOpenAtLogin() {
        let service = SMAppService.mainApp
        do {
            if service.status == .enabled { try service.unregister() } else { try service.register() }
        } catch {
            NSApp.activate()
            NSAlert(error: error).runModal()
        }
    }
}
