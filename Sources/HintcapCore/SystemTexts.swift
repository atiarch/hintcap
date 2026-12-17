/// Names that macOS's settings have for shortcuts and gestures, in every language of macOS.
public enum SystemTexts {
    /// Keys in the Keyboard settings' table.
    public static let shortcuts = [
        "cycleWindows": "Move focus to next window", "spotlight": "Show Spotlight search", "quickNote": "QuickNote",
        "fillScreen": "Fill", "restoreSize": "Return to Previous Size", "tileHalf": "Tile Left Half", "tilePair": "Arrange Left and Right",
        "captureScreen": "Save picture of screen as a file", "captureArea": "Save picture of selected area as a file",
        "copyArea": "Copy picture of selected area to the clipboard", "captureTools": "Screenshot and recording options",
    ]
    /// Keys in the Trackpad settings' table.
    public static let gestures = [
        "missionControl": "GNAME_MISSIONCONTROL", "appWindows": "GNAME_APPEXPOSE", "switchSpace": "GNAME_DASHBOARD",
        "swipeBack": "GNAME_NAVIGATION", "showDesktop": "GNAME_SHOWDESKTOP", "showApps": "GNAME_LAUNCHPAD",
        "notificationCenter": "GNAME_NOTIFICATION_CENTER", "lookUp": "GNAME_LOOKUP", "smartZoom": "GNAME_SMARTZOOM",
        "pinchZoom": "GNAME_PINCH", "rotate": "GNAME_ROTATE", "secondaryClick": "GNAME_SECONDARYCLICK",
    ]

    public static func facts(shortcutTable: [String: String], gestureTable: [String: String]) -> TipFacts {
        TipFacts(titles: shortcuts.compactMapValues { shortcutTable[$0] }.merging(gestures.compactMapValues { gestureTable[$0] }) { $1 })
    }
}
