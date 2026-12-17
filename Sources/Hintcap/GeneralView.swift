import HintcapCore
import SwiftUI

struct GeneralView: View {
    @Bindable var preferences: Preferences
    let updater: Updater
    let previewSound: () -> Void
    @State private var hasClickAccess = ClickAccess.isGranted
    @State private var opensAtLogin = LoginItem.isEnabled

    var body: some View {
        Form {
            Section {
                LabeledContent {
                    if hasClickAccess {
                        Label(localized("general.on"), systemImage: "checkmark.circle.fill").foregroundStyle(.green)
                    } else {
                        Button(localized("general.allow")) { ClickAccess.request() }
                    }
                } label: {
                    Text(localized("general.clickHints"))
                    Text(localized(hasClickAccess ? "general.clickHints.privacy" : "general.clickHints.needsAccess"))
                }
                Toggle(localized("general.reminders"), isOn: $preferences.remindersEnabled)
                Toggle(localized("general.sound"), isOn: $preferences.soundEnabled)
                    .onChange(of: preferences.soundEnabled) { previewSound() }
            }
            Section {
                ForEach(mutedApps) { app in
                    LabeledContent {
                        Button(localized("general.unmute"), systemImage: "minus.circle.fill") { preferences.mutedApps.remove(app.id) }
                            .labelStyle(.iconOnly)
                            .buttonStyle(.borderless)
                    } label: {
                        Label { Text(app.name) } icon: { Image(nsImage: app.icon).resizable().frame(width: 20, height: 20) }
                    }
                }
                Menu {
                    ForEach(runningApps) { app in
                        Button { preferences.mutedApps.insert(app.bundleID) } label: { Label { Text(app.name) } icon: { Image(nsImage: app.icon) } }
                    }
                } label: {
                    Label(localized("general.addApp"), systemImage: "plus")
                }
                .menuStyle(.button)
                .buttonStyle(.borderless)
                .menuIndicator(.hidden)
                .fixedSize()
            } header: {
                Text(localized("general.mutedApps"))
                Text(localized("general.mutedApps.detail"))
            }
            Section {
                Toggle(localized("general.openAtLogin"), isOn: $opensAtLogin)
                    .onChange(of: opensAtLogin) { _, enabled in
                        guard enabled != LoginItem.isEnabled else { return }
                        LoginItem.setEnabled(enabled)
                        opensAtLogin = LoginItem.isEnabled
                    }
                if updater.isSupported {
                    Toggle(isOn: $preferences.automaticUpdates) {
                        Text(localized("general.automaticUpdates"))
                        Text(localized("general.automaticUpdates.detail"))
                    }
                    .onChange(of: preferences.automaticUpdates) { Task { await updater.checkAutomatically() } }
                }
                LabeledContent(localized("general.version")) {
                    Text(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "")
                    if case .available(let release) = updater.state {
                        Button(String(format: localized("general.install"), release.version.description)) { Task { await updater.install() } }
                    } else if updater.isSupported {
                        Button(localized("general.checkNow")) { Task { await updater.check() } }
                            .disabled(updater.state != .idle)
                    }
                }
            }
        }
        .formStyle(.grouped)
        .scrollDisabled(true)
        .fixedSize(horizontal: false, vertical: true)
        .frame(width: 560)
        .animation(.snappy, value: preferences.mutedApps)
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in refresh() }
        .onReceive(DistributedNotificationCenter.default().publisher(for: ClickAccess.didChange)) { _ in
            // The notification comes slightly before the answer changes.
            Task {
                try? await Task.sleep(for: .milliseconds(300))
                refresh()
            }
        }
    }

    private func refresh() {
        hasClickAccess = ClickAccess.isGranted
        opensAtLogin = LoginItem.isEnabled
    }

    private struct AppInfo: Identifiable {
        let id: String
        let name: String
        let icon: NSImage
    }

    private var mutedApps: [AppInfo] {
        preferences.mutedApps.map { id in
            let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: id)
            return AppInfo(
                id: id,
                name: url.map { FileManager.default.displayName(atPath: $0.path) } ?? id,
                icon: url.map { NSWorkspace.shared.icon(forFile: $0.path) } ?? NSWorkspace.shared.icon(for: .applicationBundle))
        }
        .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    private var runningApps: [RunningApp] { RunningApp.all.filter { !preferences.mutedApps.contains($0.bundleID) } }
}
