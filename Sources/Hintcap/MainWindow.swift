import AppKit
import HintcapCore
import SwiftUI

/// The app's main window, laid out like any Mac app's settings.
final class MainWindow {
    private let makeTabs: () -> [NSTabViewItem]
    private let selection = ShortcutsSelection()
    private var window: NSWindow?
    private var selectedTab = 0

    init(library: TipLibrary, preferences: Preferences, updater: Updater, showExample: @escaping () -> Void, showWhatsNew: @escaping () -> Void) {
        makeTabs = { [selection] in
            [
                Self.tab("window.shortcuts", symbol: "keyboard", ShortcutsView(library: library, preferences: preferences, selection: selection)),
                Self.tab("window.hints", symbol: "lightbulb", HintsView(preferences: preferences, showExample: showExample)),
                Self.tab("window.general", symbol: "gearshape", GeneralView(preferences: preferences, updater: updater, showWhatsNew: showWhatsNew)),
            ]
        }
    }

    /// - Parameter app: Shows this app's shortcuts. Otherwise the window opens as it was left.
    func show(app: RunningApp? = nil) {
        if let app {
            selection.app = app
            selectedTab = 0
        }
        // An open window keeps the tab the user is on.
        let isOpen = window != nil
        let window = window ?? makeWindow()
        self.window = window
        if !isOpen || app != nil { (window.contentViewController as? NSTabViewController)?.selectedTabViewItemIndex = selectedTab }
        // The polite activate() may be ignored while another app is in front, leaving the window behind it.
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }

    private func makeWindow() -> NSWindow {
        let tabs = NSTabViewController()
        tabs.tabStyle = .toolbar
        tabs.tabViewItems = makeTabs()
        let window = NSWindow(contentViewController: tabs)
        window.styleMask = [.titled, .closable, .miniaturizable]
        window.toolbarStyle = .preference
        window.collectionBehavior = .moveToActiveSpace
        window.isReleasedWhenClosed = false
        window.center()
        // A closed window would keep its views, which take far more memory than the rest of the app.
        NotificationCenter.default.addObserver(forName: NSWindow.willCloseNotification, object: window, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.closed() }
        }
        return window
    }

    private func closed() {
        selectedTab = (window?.contentViewController as? NSTabViewController)?.selectedTabViewItemIndex ?? 0
        Task { window = nil }
    }

    private static func tab(_ title: String, symbol: String, _ view: some View) -> NSTabViewItem {
        let controller = NSHostingController(rootView: view)
        controller.sizingOptions = .preferredContentSize
        controller.title = localized(title)
        let item = NSTabViewItem(viewController: controller)
        item.label = localized(title)
        item.image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)
        return item
    }
}

/// Never visible in a menu bar app, but it is what makes ⌘W, ⌘Q and the editing shortcuts work in the window.
enum MainMenu {
    static func make() -> NSMenu {
        let app = NSMenu()
        app.addItem(withTitle: localized("menu.quit"), action: #selector(NSApplication.terminate), keyEquivalent: "q")
        app.addItem(withTitle: "Close", action: #selector(NSWindow.performClose), keyEquivalent: "w")
        app.addItem(withTitle: "Minimize", action: #selector(NSWindow.performMiniaturize), keyEquivalent: "m")
        let edit = NSMenu()
        edit.addItem(withTitle: "Undo", action: Selector(("undo:")), keyEquivalent: "z")
        edit.addItem(withTitle: "Redo", action: Selector(("redo:")), keyEquivalent: "Z")
        edit.addItem(withTitle: "Cut", action: #selector(NSText.cut), keyEquivalent: "x")
        edit.addItem(withTitle: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        edit.addItem(withTitle: "Paste", action: #selector(NSText.paste), keyEquivalent: "v")
        edit.addItem(withTitle: "Select All", action: #selector(NSText.selectAll), keyEquivalent: "a")
        let main = NSMenu()
        for menu in [app, edit] { main.addItem(withTitle: "", action: nil, keyEquivalent: "").submenu = menu }
        return main
    }
}
