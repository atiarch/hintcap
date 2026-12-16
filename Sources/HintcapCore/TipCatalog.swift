/// Every built-in tip, and the order in which they are taught.
public struct TipCatalog: Sendable {
    public let groups: [TipGroup]
    private let byID: [String: Tip]

    /// - Parameter windowCycleKey: The character that cycles an app's windows together with ⌘.
    ///   It depends on the keyboard layout: "`" on US keyboards, "<" on Turkish ones.
    public init(windowCycleKey: String = "`") {
        groups = Self.makeGroups(windowCycleKey: windowCycleKey)
        byID = Dictionary(uniqueKeysWithValues: groups.flatMap(\.tips).map { ($0.id, $0) })
    }

    public subscript(id: String) -> Tip? { byID[id] }
    public var count: Int { byID.count }

    /// The tips being taught now: the first few, in teaching order, not yet learned.
    public func current(learned: Set<String>, limit: Int = 3) -> [Tip] {
        Array(Self.teachingOrder.lazy.filter { !learned.contains($0) }.compactMap { byID[$0] }.prefix(limit))
    }

    /// Most useful first.
    public static let teachingOrder = [
        "switchApp", "hideApp", "appWindows", "reopenTab", "cycleWindows", "tabOverview", "spotlight", "addressBar",
        "swipeBack", "quickLook", "deleteWord", "showDesktop", "captureArea", "tileHalf", "switchSpace", "copyArea",
        "fillScreen", "notificationCenter", "close", "showApps", "nextTab", "lookUp", "find", "undo", "jumpWord",
        "smartZoom", "deleteLine", "rename", "moveToTrash", "moveFile", "jumpLine", "selectWord", "tabByNumber",
        "hideOthers", "swipeMail", "restoreSize", "fullScreen", "pastePlain", "emoji", "tapDrag", "parentFolder",
        "duplicate", "newFolder", "newItem", "newTab", "reload", "privateWindow", "settings", "forceQuit", "redo",
        "captureTools", "captureScreen", "lockScreen", "quit", "pinchZoom", "rotate", "secondaryClick", "missionControl",
    ]

    private static func makeGroups(windowCycleKey: String) -> [TipGroup] {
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
                keys("cycleWindows", .command, .character(windowCycleKey)),
                keys("spotlight", .command, .space),
                keys("tileHalf", .fn, .control, .left),
                keys("fillScreen", .fn, .control, .character("F")),
                keys("restoreSize", .fn, .control, .character("R")),
                keys("fullScreen", .fn, .character("F")),
                keys("newItem", .command, .character("N")),
                keys("close", .command, .character("W")),
                keys("quit", .command, .character("Q")),
                keys("settings", .command, .character(",")),
                keys("forceQuit", .command, .option, .escape),
            ]),
            TipGroup(id: "browser", tips: [
                keys("reopenTab", .command, .shift, .character("T")),
                keys("addressBar", .command, .character("L")),
                keys("newTab", .command, .character("T")),
                keys("nextTab", .control, .tab),
                keys("tabByNumber", .command, .character("1…9")),
                keys("find", .command, .character("F")),
                keys("reload", .command, .character("R")),
                keys("privateWindow", .command, .shift, .character("N")),
            ]),
            TipGroup(id: "text", tips: [
                keys("deleteWord", .option, .delete),
                keys("deleteLine", .command, .delete),
                keys("jumpWord", .option, .left),
                keys("jumpLine", .command, .left),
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
                keys("parentFolder", .command, .up),
                keys("duplicate", .command, .character("D")),
                keys("newFolder", .command, .shift, .character("N")),
            ]),
            TipGroup(id: "system", tips: [
                keys("captureArea", .command, .shift, .character("4")),
                keys("copyArea", .control, .command, .shift, .character("4")),
                keys("captureScreen", .command, .shift, .character("3")),
                keys("captureTools", .command, .shift, .character("5")),
                keys("lockScreen", .control, .command, .character("Q")),
            ]),
        ]
    }
}
