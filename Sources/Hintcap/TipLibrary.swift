import AppKit
import Carbon.HIToolbox
import HintcapCore
import Observation

/// The tips as they are right on this Mac, read from macOS and kept up to date.
@Observable final class TipLibrary {
    private(set) var catalog = TipCatalog()
    @ObservationIgnored private var facts = TipFacts()
    /// What the menus of Safari and Finder say, and which run of the app it came from.
    @ObservationIgnored private var menus: [String: (pid: pid_t, readAt: Date, facts: TipFacts)] = [:]
    private static let minimumReadInterval: TimeInterval = 10
    @ObservationIgnored private lazy var texts = SystemTexts.current

    @ObservationIgnored private var observers: [Any] = []

    init() {
        refresh()
        // Both also report changes that other apps make, such as System Settings.
        observers = [
            HotKeyObserver { [weak self] in self?.refresh() },
            DistributedNotificationCenter.default().addObserver(
                forName: Notification.Name(kTISNotifySelectedKeyboardInputSourceChanged as String), object: nil, queue: .main
            ) { [weak self] _ in MainActor.assumeIsolated { self?.refresh() } },
        ]
    }

    /// Brings everything up to date, for when the user is about to look at the tips.
    func update() {
        refresh()
        NSWorkspace.shared.runningApplications.forEach(readMenus)
    }

    /// The tips the user is learning now.
    func current(for preferences: Preferences) -> [Tip] {
        catalog.current(
            learned: preferences.known.union(TrackpadSettings.current.unavailableTips),
            frequent: preferences.habits.frequentClicks())
    }

    private func refresh() {
        // Texts first, because a menu's own wording is better. Menus last, because they are what the user sees.
        var new = texts.merging(SystemShortcuts.facts)
        for id in menus.keys.sorted() { new = new.merging(menus[id]!.facts) }
        if SystemTexts.isTranslated { new.titles = [:] }
        guard new != facts else { return }
        facts = new
        catalog = TipCatalog(new)
        log.info("tips: \(self.catalog.count) available, unavailable: \(new.unavailable.sorted().joined(separator: " "), privacy: .public)")
    }

    /// Reads the shortcuts of an app the tips are about. Nothing tells us when they change, so do it whenever the app is used.
    func readMenus(of app: NSRunningApplication) {
        let pid = app.processIdentifier
        guard let id = app.bundleIdentifier, MenuTips.apps.contains(id), AXIsProcessTrusted() else { return }
        if let last = menus[id], last.pid == pid, Date.now.timeIntervalSince(last.readAt) < Self.minimumReadInterval { return }
        Task {
            let commands = await MenuReader.read(pid)
            guard commands.isComplete, !commands.groups.isEmpty else { return }
            menus[id] = (pid, .now, MenuTips.facts(app: id, commands: commands))
            refresh()
        }
    }
}

/// Calls back when a shortcut is changed in System Settings.
private final class HotKeyObserver: NSObject {
    private static let key = "AppleSymbolicHotKeys"
    private let defaults = UserDefaults(suiteName: "com.apple.symbolichotkeys")
    private let onChange: @MainActor () -> Void

    init(onChange: @escaping @MainActor () -> Void) {
        self.onChange = onChange
        super.init()
        defaults?.addObserver(self, forKeyPath: Self.key, context: nil)
    }

    isolated deinit { defaults?.removeObserver(self, forKeyPath: Self.key) }

    nonisolated override func observeValue(forKeyPath: String?, of: Any?, change: [NSKeyValueChangeKey: Any]?, context: UnsafeMutableRawPointer?) {
        Task { @MainActor in
            // The shortcut itself takes effect a moment after its setting is saved.
            try? await Task.sleep(for: .milliseconds(300))
            onChange()
        }
    }
}

enum SystemShortcuts {
    private static let keyBindings = "/System/Library/Frameworks/AppKit.framework/Resources/StandardKeyBinding.dict"

    static var facts: TipFacts {
        let layout = KeyboardLayout.current
        let user = URL.libraryDirectory.appending(path: "KeyBindings/DefaultKeyBinding.dict")
        return SystemHotKeys.facts(stored: stored, active: active) { layout?.character(keyCode: $0) }
            .merging(TextKeyBindings.facts(system: bindings(at: URL(filePath: keyBindings)), user: bindings(at: user)))
            .merging(TipFacts(keys: ["settings": [.command, .character(settingsKey(layout))]]))
            .merging(TrackpadSettings.isScrollingNatural ? TipFacts() : TipFacts(keys: ["swipeBack": [.gesture("twoFingers"), .gesture("left")]]))
    }

    /// On Turkish layouts AppKit moves ⌘, to the key where a US keyboard has the comma, which types Ö there
    /// (or another letter on the F layout). Elsewhere it stays a comma.
    private static func settingsKey(_ layout: KeyboardLayout?) -> String {
        guard let layout, layout.id.contains("Turkish") else { return "," }
        return layout.character(keyCode: kVK_ANSI_Comma) ?? ","
    }

    private static var stored: [Int: SystemHotKeys.Entry] {
        let stored = UserDefaults(suiteName: "com.apple.symbolichotkeys")?.dictionary(forKey: "AppleSymbolicHotKeys") ?? [:]
        let entries = stored.compactMap { number, entry -> (Int, SystemHotKeys.Entry)? in
            guard let number = Int(number), let entry = entry as? [String: Any] else { return nil }
            let value = entry["value"] as? [String: Any]
            let isEnabled = (entry["enabled"] as? NSNumber)?.boolValue ?? true
            return (number, .init(isEnabled: isEnabled, parameters: value?["parameters"] as? [Int] ?? []))
        }
        return Dictionary(entries) { first, _ in first }
    }

    private static var active: [SystemHotKeys.Active] {
        var list: Unmanaged<CFArray>?
        guard CopySymbolicHotKeys(&list) == noErr, let entries = list?.takeRetainedValue() as? [[String: Any]] else { return [] }
        return entries.compactMap { entry in
            guard entry[kHISymbolicHotKeyEnabled as String] as? Bool == true, let code = entry[kHISymbolicHotKeyCode as String] as? Int,
                  let modifiers = entry[kHISymbolicHotKeyModifiers as String] as? Int else { return nil }
            return .init(keyCode: code, modifiers: modifiers)
        }
    }

    /// Leaves out bindings that run several commands.
    private static func bindings(at url: URL) -> [String: String] {
        guard let data = try? Data(contentsOf: url),
              let bindings = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any] else { return [:] }
        return bindings.compactMapValues { $0 as? String }
    }
}

/// The keyboard layout in use.
private struct KeyboardLayout {
    let id: String
    private let data: Data

    static var current: KeyboardLayout? {
        guard let source = TISCopyCurrentKeyboardLayoutInputSource()?.takeRetainedValue(),
              let id = TISGetInputSourceProperty(source, kTISPropertyInputSourceID),
              let data = TISGetInputSourceProperty(source, kTISPropertyUnicodeKeyLayoutData) else { return nil }
        return KeyboardLayout(
            id: Unmanaged<CFString>.fromOpaque(id).takeUnretainedValue() as String,
            data: Unmanaged<CFData>.fromOpaque(data).takeUnretainedValue() as Data)
    }

    /// What a key types without modifiers, in uppercase.
    func character(keyCode: Int) -> String? {
        var deadKeys: UInt32 = 0
        var length = 0
        var characters = [UniChar](repeating: 0, count: 4)
        let status = data.withUnsafeBytes {
            UCKeyTranslate(
                $0.bindMemory(to: UCKeyboardLayout.self).baseAddress, UInt16(keyCode), UInt16(kUCKeyActionDisplay), 0,
                UInt32(LMGetKbdType()), OptionBits(kUCKeyTranslateNoDeadKeysMask), &deadKeys, characters.count, &length, &characters)
        }
        guard status == noErr, length > 0, characters[0] > 0x20 else { return nil }
        return String(utf16CodeUnits: characters, count: length).uppercased()
    }
}

extension SystemTexts {
    private static let extensions = "/System/Library/ExtensionKit/Extensions/"

    /// Whether Hintcap speaks the user's language itself.
    static let isTranslated: Bool = {
        guard let own = Bundle.main.preferredLocalizations.first, let wanted = Locale.preferredLanguages.first else { return true }
        return Locale(identifier: own).language.languageCode == Locale(identifier: wanted).language.languageCode
    }()

    /// Apple doesn't document these files. If they move, the English texts remain.
    static var current: TipFacts {
        guard !isTranslated else { return TipFacts() }
        return facts(
            shortcutTable: table(extensions + "KeyboardSettings.appex/Contents/Resources/DefaultShortcutsTable.loctable"),
            gestureTable: table(extensions + "TrackpadExtension.appex/Contents/Resources/Localizable.loctable"))
    }

    nonisolated static func table(_ path: String) -> [String: String] {
        guard let data = try? Data(contentsOf: URL(filePath: path)),
              let languages = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any],
              let language = Bundle.preferredLocalizations(from: Array(languages.keys), forPreferences: Locale.preferredLanguages).first
        else { return [:] }
        return (languages[language] as? [String: Any])?.compactMapValues { $0 as? String } ?? [:]
    }
}
