/// Finds the built-in tips among the commands of the apps they are about.
public enum MenuTips {
    private static let safari = "com.apple.Safari"
    private static let finder = "com.apple.finder"
    public static let apps: Set = [safari, finder]

    /// Safari names its menu items, whatever the language.
    private static let safariCommands = [
        "settings": "Preferences", "hideApp": "HideApplication", "hideOthers": "HideOthers", "quit": "QuitApplication",
        "newItem": "NewWindow", "closeAll": "CloseAllWindows", "reopenTab": "ReopenLastClosedTab", "addressBar": "OpenLocation",
        "newTab": "NewTab", "nextTab": "ShowNextTab", "find": "Find", "findNext": "FindNext", "reload": "ReloadPage",
        "privateWindow": "NewPrivateWindow", "undo": "Undo", "redo": "Redo", "pastePlain": "PasteAndMatchStyle",
    ]
    /// The Apple menu is the same in every app.
    private static let appleCommands = ["lockScreen": "_lockScreenRequested:"]
    private static let finderCommands = [
        "moveToTrash": "cmdMoveToTrash:", "moveFile": "cmdMoveItemsHere:", "goToFolder": "cmdGoTo:", "downloads": "cmdGoToDownloads:",
        "parentFolder": "cmdOpenParent:", "duplicate": "cmdDuplicate:", "newFolder": "cmdNewFolder:", "folderFromSelection": "cmdGroupAsFolder:",
    ]
    /// Commands that every app shares. They are only used to find the icon.
    static let standardCommands = [
        "hideApp": "hide:", "hideOthers": "hideOtherApplications:", "quit": "terminate:", "settings": "orderFrontPreferencesPanel:",
        "close": "performClose:", "closeAll": "closeAll:", "cycleWindows": "_cycleWindows:", "fillScreen": "_zoomFill:",
        "undo": "undo:", "redo": "redo:", "pastePlain": "pasteAsPlainText:", "emoji": "orderFrontCharacterPalette:",
        "dictation": "startDictation:", "nextTab": "selectNextTab:",
    ]
    /// These titles name the app or what was just done, as in "Undo Close Tab".
    private static let changingTitles: Set = ["hideApp", "quit", "undo", "redo"]

    public static func facts(app: String, commands: AppCommands) -> TipFacts {
        var facts = TipFacts()
        func add(_ tip: String, _ command: Tip) {
            facts.keys[tip] = command.keys
            // The app's own commands may have no icon where the shared one does.
            facts.icons[tip] = command.icons + (standardCommands[tip].map { [.command($0)] } ?? [])
            if case .literal(let title) = command.text, !changingTitles.contains(tip) {
                facts.titles[tip] = title.hasSuffix("…") ? String(title.dropLast()) : title
            }
        }
        let identifiers = app == safari ? safariCommands : app == finder ? finderCommands : [:]
        for (tip, identifier) in identifiers.merging(appleCommands, uniquingKeysWith: { $1 }) {
            if let command = commands.byIdentifier[identifier] { add(tip, command) }
        }
        // If Finder's commands can't be identified, at least check that the shortcuts are there.
        // A menu that was read in part proves nothing about what is missing.
        if app == finder, commands.isComplete, !commands.groups.isEmpty {
            let factory = TipCatalog()
            let found = Dictionary(commands.groups.flatMap(\.tips).map { (Set($0.keys), $0) }) { first, _ in first }
            for tip in finderCommands.keys where facts.keys[tip] == nil {
                guard let keys = factory[tip]?.keys else { continue }
                if let command = found[Set(keys)] { add(tip, command) } else { facts.unavailable.insert(tip) }
            }
        }
        return facts
    }
}
