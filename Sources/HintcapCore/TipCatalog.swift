/// Every built-in tip, and the order in which they are taught.
public struct TipCatalog: Sendable {
    public let groups: [TipGroup]
    private let byID: [String: Tip]

    /// The tips as Hintcap knows them, corrected by what this Mac says.
    public init(_ facts: TipFacts = TipFacts()) {
        groups = Self.builtIn.map { group in
            TipGroup(id: group.id, tips: group.tips.filter { !facts.unavailable.contains($0.id) }.map { tip in
                Tip(id: tip.id, keys: facts.keys[tip.id] ?? tip.keys, text: facts.titles[tip.id].map(TipText.literal),
                    icons: facts.icons[tip.id] ?? MenuTips.standardCommands[tip.id].map { [.command($0)] } ?? [])
            })
        }
        byID = Dictionary(uniqueKeysWithValues: groups.flatMap(\.tips).map { ($0.id, $0) })
    }

    public subscript(id: String) -> Tip? { byID[id] }
    public var count: Int { byID.count }

    /// The tips being taught now: the first few that aren't learned yet.
    /// - Parameter frequent: What the user often does the slow way, and how often. These come before the teaching order.
    public func current(learned: Set<String>, frequent: [String: Double] = [:], limit: Int = 3) -> [Tip] {
        let order = Self.teachingOrder.enumerated().sorted {
            (frequent[$1.element] ?? 0, $0.offset) < (frequent[$0.element] ?? 0, $1.offset)
        }
        return Array(order.lazy.map(\.element).filter { !learned.contains($0) }.compactMap { byID[$0] }.prefix(limit))
    }

    /// Most useful first.
    public static let teachingOrder = [
        "switchApp", "hideApp", "appWindows", "reopenTab", "cycleWindows", "tabOverview", "spotlight", "addressBar",
        "swipeBack", "quickLook", "deleteWord", "showDesktop", "captureArea", "tileHalf", "openInNewTab", "tilePair", "switchSpace", "copyArea",
        "fillScreen", "notificationCenter", "close", "showApps", "nextTab", "lookUp", "find", "findNext", "controlCenter", "undo", "jumpWord",
        "smartZoom", "deleteLine", "rename", "moveToTrash", "moveFile", "dragCopy", "downloads", "jumpLine", "jumpDocument", "selectWord", "tabByNumber",
        "quickNote", "dictation", "viewModes", "hideOthers", "closeAll", "fineVolume", "swipeMail", "restoreSize", "fullScreen", "pastePlain", "emoji", "tapDrag", "parentFolder",
        "goToFolder", "folderFromSelection", "showNotifications", "duplicate", "newFolder", "newItem", "newTab", "reload", "privateWindow", "settings", "forceQuit", "redo",
        "captureTools", "captureScreen", "lockScreen", "quit", "pinchZoom", "rotate", "secondaryClick", "missionControl",
    ]

    private static let builtIn: [TipGroup] = {
        func gesture(_ id: String, _ steps: String...) -> Tip { Tip(id: id, keys: steps.map(Key.gesture)) }
        func keys(_ id: String, _ keys: Key...) -> Tip { Tip(id: id, keys: keys) }
        return [
            TipGroup(id: "trackpad", tips: [
                gesture("appWindows", "threeFingers", "down"),
                gesture("switchSpace", "threeFingers", "leftOrRight"),
                gesture("swipeBack", "twoFingers", "right"),
                gesture("tabOverview", "twoFingers", "pinch"),
                gesture("showDesktop", "thumbAndThree", "spread"),
                gesture("showApps", "thumbAndThree", "pinch"),
                gesture("notificationCenter", "twoFingers", "fromRightEdge"),
                gesture("lookUp", "forceClick"),
                gesture("smartZoom", "twoFingers", "doubleTap"),
                gesture("swipeMail", "twoFingers", "leftOrRight"),
                gesture("tapDrag", "doubleTap", "drag"),
                gesture("pinchZoom", "twoFingers", "spreadOrPinch"),
                gesture("rotate", "twoFingers", "turn"),
                gesture("secondaryClick", "twoFingers", "tap"),
                gesture("missionControl", "threeFingers", "up"),
            ]),
            TipGroup(id: "windows", tips: [
                keys("switchApp", .command, .tab),
                keys("hideApp", .command, .character("H")),
                keys("hideOthers", .command, .option, .character("H")),
                keys("cycleWindows", .command, .character("`")),
                keys("spotlight", .command, .space),
                keys("tileHalf", .fn, .control, .left),
                keys("tilePair", .fn, .control, .shift, .left),
                keys("fillScreen", .fn, .control, .character("F")),
                keys("restoreSize", .fn, .control, .character("R")),
                keys("fullScreen", .fn, .character("F")),
                keys("newItem", .command, .character("N")),
                keys("close", .command, .character("W")),
                keys("closeAll", .command, .option, .character("W")),
                keys("quit", .command, .character("Q")),
                keys("settings", .command, .character(",")),
                keys("forceQuit", .command, .option, .escape),
            ]),
            TipGroup(id: "browser", tips: [
                keys("reopenTab", .command, .shift, .character("T")),
                keys("openInNewTab", .command, .gesture("click")),
                keys("addressBar", .command, .character("L")),
                keys("newTab", .command, .character("T")),
                keys("nextTab", .control, .tab),
                keys("tabByNumber", .command, .character("1…9")),
                keys("find", .command, .character("F")),
                keys("findNext", .command, .character("G")),
                keys("reload", .command, .character("R")),
                keys("privateWindow", .command, .shift, .character("N")),
            ]),
            TipGroup(id: "text", tips: [
                keys("deleteWord", .option, .delete),
                keys("deleteLine", .command, .delete),
                keys("jumpWord", .option, .left),
                keys("jumpLine", .command, .left),
                keys("jumpDocument", .command, .up),
                keys("selectWord", .shift, .option, .left),
                keys("undo", .command, .character("Z")),
                keys("redo", .command, .shift, .character("Z")),
                keys("pastePlain", .command, .option, .shift, .character("V")),
                keys("emoji", .control, .command, .space),
            ]),
            TipGroup(id: "finder", tips: [
                keys("quickLook", .space),
                keys("rename", .enter),
                keys("moveToTrash", .command, .delete),
                keys("moveFile", .command, .option, .character("V")),
                keys("dragCopy", .option, .gesture("drag")),
                keys("viewModes", .command, .character("1…4")),
                keys("goToFolder", .command, .shift, .character("G")),
                keys("downloads", .command, .option, .character("L")),
                keys("parentFolder", .command, .up),
                keys("duplicate", .command, .character("D")),
                keys("newFolder", .command, .shift, .character("N")),
                keys("folderFromSelection", .control, .command, .character("N")),
            ]),
            TipGroup(id: "system", tips: [
                keys("controlCenter", .fn, .character("C")),
                keys("showNotifications", .fn, .character("N")),
                keys("quickNote", .fn, .character("Q")),
                keys("dictation", .fn, .character("D")),
                keys("fineVolume", .option, .shift, .volume),
                keys("captureArea", .command, .shift, .character("4")),
                keys("copyArea", .control, .command, .shift, .character("4")),
                keys("captureScreen", .command, .shift, .character("3")),
                keys("captureTools", .command, .shift, .character("5")),
                keys("lockScreen", .control, .command, .character("Q")),
            ]),
        ]
    }()
}
