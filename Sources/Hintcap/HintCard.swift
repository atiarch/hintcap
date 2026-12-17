import HintcapCore
import SwiftUI

@Observable final class CardState {
    var hint: Hint?
    var gesture: GestureAnimation?
    var isShown = false
    /// How many keys are lit, counted from the first one to press.
    var pressedKeys = 0
    var isBelowAnchor = true
    var scale: CGFloat = 1
}

struct CardStage: View {
    let state: CardState
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GlassEffectContainer {
            if state.isShown, let hint = state.hint {
                HintCard(hint: hint, gesture: state.gesture, pressedKeys: state.pressedKeys, scale: state.scale)
                    // Comes from the side of what it is about.
                    .transition(reduceMotion ? .opacity : .offset(y: state.isBelowAnchor ? -8 : 8).combined(with: .opacity))
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

struct HintCard: View {
    static let gestureHeight: CGFloat = 44

    let hint: Hint
    let gesture: GestureAnimation?
    let pressedKeys: Int
    var scale: CGFloat = 1
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        HStack(spacing: 12 * scale) {
            HStack(spacing: 4 * scale) {
                if let gesture { GestureView(animation: gesture, height: Self.gestureHeight * scale).padding(.trailing, 4 * scale) }
                ForEach(Array(hint.tip.keys.enumerated()), id: \.offset) { index, key in
                    KeyCap(key: key, isPressed: index < pressedKeys, scale: scale)
                }
            }
            HStack(spacing: 6 * scale) {
                Text(hint.tip.title).fontWeight(.medium)
                if hint.reason.needsExplanation { Text(hint.reason.title).opacity(0.65) }
            }
            .font(.system(size: 14 * scale))
        }
        .lineLimit(1)
        .fixedSize()
        .padding(.vertical, 6 * scale)
        .padding(.leading, 6 * scale)
        .padding(.trailing, 16 * scale)
        // Glass alone leaves white text too faint over a white page.
        .background(colorScheme == .dark ? Color.black.opacity(0.42) : Color.white.opacity(0.3), in: .rect(cornerRadius: 15 * scale))
        .glassEffect(.regular, in: .rect(cornerRadius: 15 * scale))
        .glassEffectTransition(.materialize)
    }
}

struct KeyCap: View {
    let key: Key
    let isPressed: Bool
    let scale: CGFloat

    var body: some View {
        VStack(spacing: 0) {
            if let symbol = key.symbolName {
                Image(systemName: symbol)
                    .font(.system(size: (key.legend == nil ? 13 : 11) * scale, weight: .medium))
                    .frame(height: 15 * scale)
            }
            if let legend = key.legend {
                Text(legend).font(.system(size: 9 * scale, weight: .medium)).opacity(0.9)
            }
            if let label = key.label {
                Text(label).font(.system(size: (key.isGesture ? 13 : 15) * scale, weight: .semibold))
            }
        }
        .foregroundStyle(isPressed ? AnyShapeStyle(.white) : AnyShapeStyle(.primary))
        .padding(.horizontal, 7 * scale)
        .frame(minWidth: 34 * scale, minHeight: 34 * scale)
        .background(isPressed ? AnyShapeStyle(Color.accentColor) : AnyShapeStyle(.primary.opacity(0.12)), in: .rect(cornerRadius: 9 * scale))
    }
}
