import HintcapCore
import SwiftUI

/// When, where and how hints appear.
struct HintsView: View {
    @Bindable var preferences: Preferences
    let showExample: () -> Void
    @State private var isResetting = false
    @State private var hasAccess = ClickAccess.isGranted

    var body: some View {
        Form {
            Section(localized("hints.when")) {
                Toggle(localized("hints.click"), isOn: $preferences.clickHintsEnabled)
                Picker(localized("hints.hover"), selection: $preferences.hoverDelay) {
                    Text(localized("hints.off")).tag(0.0)
                    Divider()
                    ForEach([0.3, 0.5, 1], id: \.self) { Text(time($0)).tag($0) }
                }
                .disabled(!hasAccess)
                Toggle(localized("hints.missionControl"), isOn: $preferences.missionControlHintsEnabled)
                Toggle(localized("hints.windows"), isOn: $preferences.windowHintsEnabled)
                Picker(localized("hints.reminders"), selection: $preferences.reminderInterval) {
                    Text(localized("hints.off")).tag(0.0)
                    Divider()
                    ForEach([15, 30, 60, 120], id: \.self) { Text(time(Double($0 * 60))).tag(Double($0 * 60)) }
                }
                Picker(localized("hints.frequency"), selection: $preferences.frequency) {
                    Text(localized("hints.frequency.often")).tag(HintFrequency.often)
                    Text(localized("hints.frequency.normal")).tag(HintFrequency.normal)
                    Text(localized("hints.frequency.rarely")).tag(HintFrequency.rarely)
                }
            }
            Section {
                Picker(selection: $preferences.cardPosition) {
                    Text(localized("hints.position.pointer")).tag(CardPosition.pointer)
                    Text(localized("hints.position.menuBar")).tag(CardPosition.menuBar)
                    Text(localized("hints.position.bottom")).tag(CardPosition.bottom)
                } label: {
                    Text(localized("hints.position"))
                    if preferences.cardPosition == .pointer { Text(localized("hints.position.detail")) }
                }
                Picker(localized("hints.size"), selection: $preferences.cardSize) {
                    Text(localized("hints.size.small")).tag(CardSize.small)
                    Text(localized("hints.size.medium")).tag(CardSize.medium)
                    Text(localized("hints.size.large")).tag(CardSize.large)
                }
                .pickerStyle(.segmented)
                Picker(localized("hints.duration"), selection: $preferences.cardDuration) {
                    ForEach([3.0, 5, 8], id: \.self) { Text(time($0)).tag($0) }
                }
                Toggle(localized("hints.sound"), isOn: $preferences.soundEnabled)
            } header: {
                HStack {
                    Text(localized("hints.card"))
                    Spacer()
                    Button(localized("hints.example"), action: showExample).controlSize(.small)
                }
            }
            Section(localized("hints.learning")) {
                Toggle(isOn: $preferences.learnsFromKeyboard) {
                    Text(localized("hints.learnsFromKeyboard"))
                    Text(localized("hints.learnsFromKeyboard.detail"))
                }
                LabeledContent(localized("hints.progress")) {
                    Button(localized("hints.reset")) { isResetting = true }
                }
            }
        }
        .formStyle(.grouped)
        .scrollDisabled(true)
        .fixedSize(horizontal: false, vertical: true)
        .frame(width: 560)
        .onAppear { hasAccess = ClickAccess.isGranted }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in hasAccess = ClickAccess.isGranted }
        // Seeing the card says more than the name of a setting.
        .onChange(of: preferences.cardPosition) { showExample() }
        .onChange(of: preferences.cardSize) { showExample() }
        .onChange(of: preferences.soundEnabled) { _, isOn in if isOn { showExample() } }
        .confirmationDialog(localized("hints.reset.question"), isPresented: $isResetting) {
            Button(localized("hints.reset.confirm"), role: .destructive) { preferences.resetProgress() }
        } message: {
            Text(localized("hints.reset.detail"))
        }
    }

    private func time(_ seconds: TimeInterval) -> String {
        Duration.seconds(seconds).formatted(
            .units(allowed: [.hours, .minutes, .seconds], width: .wide, fractionalPart: .show(length: seconds == seconds.rounded() ? 0 : 1)))
    }
}
