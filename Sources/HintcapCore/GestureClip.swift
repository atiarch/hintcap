/// Which part of System Settings' trackpad movie shows a gesture.
///
/// The movie has a chapter for each gesture. Most show it in the first half and undo it in the second.
public struct GestureClip: Equatable, Sendable {
    public let chapter: String
    /// From 0, the chapter's start, to 1, its end.
    public let part: ClosedRange<Double>

    public init?(tip id: String, naturalScrolling: Bool) {
        let direction = naturalScrolling ? "-Natural" : ""
        let gesture = 0...0.5, whole = 0...1.0
        switch id {
        case "appWindows": (chapter, part) = ("Exposé-3F", gesture)
        case "missionControl": (chapter, part) = ("MissionControl-3F", gesture)
        case "switchSpace": (chapter, part) = ("SwipeBetweenFullScreen-3F" + direction, whole)
        case "swipeBack": (chapter, part) = ("SwipeBetweenPages-2F" + direction, gesture)
        case "swipeMail": (chapter, part) = ("SwipeBetweenPages-2F" + direction, whole)
        case "showDesktop": (chapter, part) = ("ShowDesktop", gesture)
        case "showApps": (chapter, part) = ("Launchpad", gesture)
        case "notificationCenter": (chapter, part) = ("NotificationCenter", gesture)
        case "lookUp": (chapter, part) = ("LookUp_DataDetector-1F", whole)
        case "smartZoom": (chapter, part) = ("SmartZoom", gesture)
        case "rotate": (chapter, part) = ("Rotate", whole)
        case "secondaryClick": (chapter, part) = ("SecondaryClick-2F", whole)
        // Spreads and pinches, then does both again at another angle.
        case "pinchZoom": (chapter, part) = ("ZoomIn_Out", gesture)
        case "tabOverview": (chapter, part) = ("ZoomIn_Out", 0.25...0.5)
        default: return nil
        }
    }
}
