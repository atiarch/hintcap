import AppKit
import HintcapCore
import SwiftUI

extension Changelog {
    /// In the user's language where it's translated, otherwise in English.
    static var bundled: Changelog {
        let file = Bundle.main.url(forResource: "Changelog", withExtension: "md")
            ?? Bundle.main.url(forResource: "Changelog", withExtension: "md", subdirectory: nil, localization: "en")
        return Changelog(markdown: file.flatMap { try? String(contentsOf: $0, encoding: .utf8) } ?? "")
    }
}

/// Shows what changed. Opens only when asked: nobody wants a window after an update.
final class WhatsNewWindow {
    private let preferences: Preferences
    private let updater: Updater
    private var window: NSWindow?

    init(preferences: Preferences, updater: Updater) {
        self.preferences = preferences
        self.updater = updater
    }

    func show() {
        preferences.seenVersion = updater.current?.description
        let window = window ?? makeWindow()
        self.window = window
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }

    private func makeWindow() -> NSWindow {
        let window = NSWindow(contentViewController: NSHostingController(rootView: WhatsNewView(changelog: .bundled, updater: updater)))
        window.title = localized("window.whatsNew")
        window.styleMask = [.titled, .closable]
        window.collectionBehavior = .moveToActiveSpace
        window.isReleasedWhenClosed = false
        window.center()
        NotificationCenter.default.addObserver(forName: NSWindow.willCloseNotification, object: window, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.closed() }
        }
        return window
    }

    private func closed() { Task { window = nil } }
}

struct WhatsNewView: View {
    let changelog: Changelog
    let updater: Updater

    var body: some View {
        Form {
            if let release = updater.available, !release.changes.isEmpty {
                section(for: Changelog.Entry(version: release.version, changes: release.changes)) {
                    Button(String(format: localized("general.install"), release.version.description)) { Task { await updater.install() } }
                }
            }
            ForEach(changelog.entries) { entry in
                section(for: entry) {
                    if let date = entry.date { Text(date, format: .dateTime.day().month(.wide).year()).foregroundStyle(.secondary) }
                }
            }
        }
        .formStyle(.grouped)
        .frame(width: 480, height: 440)
    }

    private func section(for entry: Changelog.Entry, @ViewBuilder accessory: () -> some View) -> some View {
        Section {
            ForEach(entry.changes, id: \.self) { change in
                Text((try? AttributedString(markdown: change)) ?? AttributedString(change)).textSelection(.enabled)
            }
        } header: {
            HStack(alignment: .firstTextBaseline) {
                Text(String(format: localized("update.version"), entry.version.description))
                Spacer()
                accessory().font(.body)
            }
        }
    }
}
