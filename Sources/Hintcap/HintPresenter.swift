import AppKit
import HintcapCore
import SwiftUI

/// Shows one card at a time in a panel that never takes focus or clicks.
final class HintPresenter {
    /// Room around the card for its shadow and the spring's overshoot.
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
        log.info("show \(hint.tip.id, privacy: .public) (\(hint.reason.rawValue, privacy: .public))")

        let size = NSHostingView(rootView: HintCard(hint: hint, pressedKeys: 0, scale: preferences.cardSize.scale)).fittingSize
        let placement = CardPlacement(anchor: anchor, size: size, visibleFrame: frame)

        presentation?.cancel()
        state.isShown = false
        state.pressedKeys = 0
        state.hint = hint
        state.scale = preferences.cardSize.scale
        state.growthAnchor = UnitPoint(x: placement.anchorX, y: placement.growsDownward ? 0 : 1)
        panel.setFrame(CGRect(origin: placement.origin, size: size).insetBy(dx: -Self.padding, dy: -Self.padding), display: true)
        panel.orderFrontRegardless()

        // A burst of cards makes one sound, not many.
        if !silently, Date.now.timeIntervalSince(soundPlayedAt) > Self.soundGap { playSound() }
        presentation = Task { await present(keyCount: hint.tip.keys.count) }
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
            withAnimation(.snappy(duration: 0.24, extraBounce: 0.06)) { state.isShown = true }
            try await Task.sleep(for: .milliseconds(160))
            for pressed in 1...max(keyCount, 1) {
                withAnimation(.snappy(duration: 0.18)) { state.pressedKeys = pressed }
                try await Task.sleep(for: .milliseconds(110))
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
    }
}
