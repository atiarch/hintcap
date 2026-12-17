/// Which trackpad gestures are turned off in System Settings, so that Hintcap doesn't teach them.
public struct TrackpadSettings: Sendable {
    /// Reads a setting as a number, or nil if the user never changed it.
    public typealias Reader = (_ key: String) -> Int?

    public let unavailableTips: Set<String>

    /// - Parameters:
    ///   - trackpad: The `com.apple.AppleMultitouchTrackpad` domain.
    ///   - dock: The `com.apple.dock` domain.
    ///   - global: The global domain.
    public init(trackpad: Reader, dock: Reader, global: Reader) {
        func isOn(_ value: Int?, default: Bool = true) -> Bool { value.map { $0 != 0 } ?? `default` }
        // 2 means the three-finger swipe is used by the system. It is 0 when the gesture is off, moved to
        // four fingers or replaced by three-finger drag, and 1 when it swipes between pages instead.
        func isSystemSwipe(_ key: String) -> Bool { trackpad(key) ?? 2 == 2 }

        let verticalSwipe = isSystemSwipe("TrackpadThreeFingerVertSwipeGesture")
        let thumbPinch = isOn(trackpad("TrackpadFourFingerPinchGesture")) || isOn(trackpad("TrackpadFiveFingerPinchGesture"))
        let available = [
            "missionControl": verticalSwipe && isOn(dock("showMissionControlGestureEnabled")),
            "appWindows": verticalSwipe && isOn(dock("showAppExposeGestureEnabled")),
            "switchSpace": isSystemSwipe("TrackpadThreeFingerHorizSwipeGesture"),
            "showDesktop": thumbPinch && isOn(dock("showDesktopGestureEnabled")),
            "showApps": thumbPinch && isOn(dock("showLaunchpadGestureEnabled")),
            "swipeBack": isOn(global("AppleEnableSwipeNavigateWithScrolls")),
            "notificationCenter": isOn(trackpad("TrackpadTwoFingerFromRightEdgeSwipeGesture")),
            "lookUp": isOn(global("com.apple.trackpad.forceClick")) && !isOn(trackpad("ForceSuppressed"), default: false),
            "smartZoom": isOn(trackpad("TrackpadTwoFingerDoubleTapGesture")),
            "tapDrag": isOn(trackpad("Clicking"), default: false) && isOn(trackpad("Dragging"), default: false),
            "pinchZoom": isOn(trackpad("TrackpadPinch")),
            "tabOverview": isOn(trackpad("TrackpadPinch")),
            "rotate": isOn(trackpad("TrackpadRotate")),
            "secondaryClick": isOn(trackpad("TrackpadRightClick")),
        ]
        unavailableTips = Set(available.filter { !$0.value }.keys)
    }
}
