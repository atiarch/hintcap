import CoreGraphics
import Foundation

/// Where cards appear.
public enum CardPosition: String, CaseIterable, Sendable {
    case pointer, menuBar, bottom

    /// - Parameter natural: Where the card would go next to what it is about.
    public func anchor(_ natural: CardAnchor, iconX: CGFloat?) -> CardAnchor {
        switch self {
        case .pointer: natural
        // The bottom is asked for only in Mission Control, where the menu bar is covered.
        case .menuBar: natural == .bottom ? .bottom : .menuBar(iconX: iconX)
        case .bottom: .bottom
        }
    }
}

public enum CardSize: String, CaseIterable, Sendable {
    case small, medium, large

    public var scale: CGFloat {
        switch self {
        case .small: 1
        case .medium: 1.25
        case .large: 1.55
        }
    }
}

/// How soon the same hint may come back.
public enum HintFrequency: String, CaseIterable, Sendable {
    case often, normal, rarely

    var gapFactor: Double {
        switch self {
        case .often: 0.2
        case .normal: 1
        case .rarely: 6
        }
    }

    /// Apps have countless menu commands, so each of their hints retires by itself after this many times.
    public var maxMenuHints: Int {
        switch self {
        case .often: 16
        case .normal: 8
        case .rarely: 4
        }
    }
}
