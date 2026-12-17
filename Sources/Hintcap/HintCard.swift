import HintcapCore
import SwiftUI

@Observable final class CardState {
    var hint: Hint?
    var isShown = false
    /// How many keys are lit, counted from the first one to press.
    var pressedKeys = 0
    var growthAnchor = UnitPoint.bottom
}

struct CardStage: View {
    let state: CardState
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            if state.isShown, let hint = state.hint {
                HintCard(hint: hint, pressedKeys: state.pressedKeys)
                    .transition(reduceMotion ? .opacity : .scale(scale: 0.82, anchor: state.growthAnchor).combined(with: .opacity))
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

struct HintCard: View {
    let hint: Hint
    let pressedKeys: Int
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        HStack(spacing: 18) {
            HStack(spacing: 7) {
                ForEach(Array(hint.tip.keys.enumerated()), id: \.offset) { index, key in
                    KeyCap(key: key, isPressed: index < pressedKeys)
                }
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(hint.reason.title).font(.system(size: 13)).opacity(0.75)
                HStack(spacing: 7) {
                    if let icon = hint.tip.icon { Image(nsImage: icon).accessibilityHidden(true) }
                    Text(hint.tip.title)
                }
                .font(.system(size: 18, weight: .medium))
            }
        }
        .lineLimit(1)
        .fixedSize()
        .padding(.vertical, 10)
        .padding(.leading, 10)
        .padding(.trailing, 24)
        // Glass alone leaves white text too faint over a white page.
        .background(colorScheme == .dark ? Color.black.opacity(0.42) : Color.white.opacity(0.3), in: .rect(cornerRadius: 22))
        .glassEffect(.regular, in: .rect(cornerRadius: 22))
    }
}

struct KeyCap: View {
    let key: Key
    let isPressed: Bool

    var body: some View {
        VStack(spacing: 1) {
            if let symbol = key.symbolName {
                Image(systemName: symbol)
                    .font(.system(size: key.legend == nil ? 18 : 15, weight: .medium))
                    .frame(height: 22)
            }
            if let legend = key.legend {
                Text(legend).font(.system(size: 10, weight: .medium)).opacity(isPressed ? 1 : 0.7)
            }
            if let label = key.label {
                Text(label).font(.system(size: key.isGesture ? 17 : 21, weight: .semibold))
            }
        }
        .foregroundStyle(isPressed ? AnyShapeStyle(.white) : AnyShapeStyle(.primary))
        .padding(.horizontal, 10)
        .frame(minWidth: 48, minHeight: 48)
        .background(isPressed ? AnyShapeStyle(Color.accentColor) : AnyShapeStyle(.primary.opacity(0.12)), in: .rect(cornerRadius: 12))
        .scaleEffect(isPressed ? 1 : 0.94)
    }
}
