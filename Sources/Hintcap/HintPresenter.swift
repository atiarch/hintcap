import AppKit
import HintcapCore
import SwiftUI

/// Shows one card at a time in a panel that never takes focus or clicks.
final class HintPresenter {
    /// Room around the card for its shadow and movement.
    private static let padding: CGFloat = 40
    private static let soundGap: TimeInterval = 8

    private let preferences: Preferences
    private let state = CardState()
    private let sound = NSSound(named: "Tink")
    private var soundPlayedAt = Date.distantPast
    private var presentation: Task<Void, Never>?

    private lazy var panel: NSPanel = {
        let panel = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.level = .statusBar
        panel.ignoresMouseEvents = true
        panel.hidesOnDeactivate = false
        panel.animationBehavior = .none
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        let view = NSHostingView(rootView: CardStage(state: state))
        view.sizingOptions = []
        panel.contentView = view
        return panel
    }()

    init(preferences: Preferences) { self.preferences = preferences }

    func show(_ hint: Hint, at anchor: CardAnchor, silently: Bool = false) {
        guard let frame = screen(for: anchor)?.visibleFrame else { return }
        presentation?.cancel()
        presentation = Task {
            let reduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
            let isDark = NSApp.effectiveAppearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
            let height = HintCard.gestureHeight * preferences.cardSize.scale * (screen(for: anchor)?.backingScaleFactor ?? 2)
            let gesture = reduceMotion ? nil : await GestureAnimation.load(for: hint.tip, isDark: isDark, height: height)
            guard !Task.isCancelled else { return }
            place(hint, gesture: gesture, at: anchor, in: frame)
            // A burst of cards makes one sound, not many.
            if !silently, Date.now.timeIntervalSince(soundPlayedAt) > Self.soundGap { playSound() }
            await present(keyCount: hint.tip.keys.count)
        }
    }

    private func place(_ hint: Hint, gesture: GestureAnimation?, at anchor: CardAnchor, in frame: CGRect) {
        log.info("show \(hint.tip.id, privacy: .public) (\(hint.reason.rawValue, privacy: .public))")
        let size = NSHostingView(rootView: HintCard(hint: hint, gesture: gesture, pressedKeys: 0, scale: preferences.cardSize.scale)).fittingSize
        let placement = CardPlacement(anchor: anchor, size: size, visibleFrame: frame)

        state.isShown = false
        state.pressedKeys = 0
        state.hint = hint
        state.gesture = gesture
        state.scale = preferences.cardSize.scale
        state.isBelowAnchor = placement.isBelowAnchor
        panel.setFrame(CGRect(origin: placement.origin, size: size).insetBy(dx: -Self.padding, dy: -Self.padding), display: true)
        panel.orderFrontRegardless()
    }

    func hide() {
        presentation?.cancel()
        presentation = Task { try? await dismiss() }
    }

    private func screen(for anchor: CardAnchor) -> NSScreen? {
        guard let point = anchor.point else { return .main }
        return NSScreen.screens.first { NSMouseInRect(point, $0.frame, false) } ?? .main
    }

    private func playSound() {
        guard preferences.soundEnabled, let sound else { return }
        soundPlayedAt = .now
        sound.stop()
        sound.volume = 0.25
        sound.play()
    }

    private func present(keyCount: Int) async {
        do {
            try await Task.sleep(for: .milliseconds(1))   // lets SwiftUI settle the hidden state first
            withAnimation(.smooth(duration: 0.3)) { state.isShown = true }
            // The keys light up in the order to press them, once they can be read.
            try await Task.sleep(for: .milliseconds(240))
            for pressed in 0..<keyCount {
                withAnimation(.smooth(duration: 0.2)) { state.pressedKeys = pressed + 1 }
                try await Task.sleep(for: .milliseconds(130))
            }
            try await Task.sleep(for: .seconds(preferences.cardDuration))
            try await dismiss()
        } catch {
            // Replaced by a newer card, which now owns the panel.
        }
    }

    private func dismiss() async throws {
        withAnimation(.smooth(duration: 0.18)) { state.isShown = false }
        try await Task.sleep(for: .milliseconds(250))
        panel.orderOut(nil)
        state.gesture = nil
    }
}
