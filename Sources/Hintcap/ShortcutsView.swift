import HintcapCore
import SwiftUI

/// Which shortcuts the window shows: the built-in ones, or those of one app.
@Observable final class ShortcutsSelection {
    var app: RunningApp?
}

/// Every shortcut, searchable, with a checkbox for the ones the user knows.
struct ShortcutsView: View {
    let library: TipLibrary
    @Bindable var preferences: Preferences
    @Bindable var selection: ShortcutsSelection
    @State private var query = ""
    @State private var unavailable: Set<String> = []
    @State private var commands: AppCommands?
    @State private var apps: [RunningApp] = []

    private struct Section: Identifiable {
        let id: String
        let title: String
        let tips: [Tip]
    }

    var body: some View {
        let sections = matchingSections
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                Picker(localized("shortcuts.source"), selection: $selection.app) {
                    Text(localized("shortcuts.everywhere")).tag(RunningApp?.none)
                    Divider()
                    ForEach(apps) { app in
                        Label { Text(app.name) } icon: { Image(nsImage: app.icon) }.tag(Optional(app))
                    }
                }
                .labelsHidden()
                .fixedSize()
                SearchField(text: $query, prompt: localized("shortcuts.search"))
            }
            .controlSize(.large)
            .padding([.horizontal, .top], 20)
            .padding(.bottom, 4)
            Form {
                ForEach(sections) { section in
                    let hasIcons = section.tips.contains { $0.icon != nil }
                    SwiftUI.Section(section.title) {
                        ForEach(Array(section.tips.enumerated()), id: \.offset) { _, tip in
                            Toggle(isOn: learned(tip)) {
                                HStack(spacing: 6) {
                                    if hasIcons {
                                        ZStack { if let icon = tip.icon { Image(nsImage: icon) } }
                                            .foregroundStyle(.secondary)
                                            .frame(width: 22)
                                            .accessibilityHidden(true)
                                    }
                                    Text(tip.title)
                                    Spacer()
                                    Text(tip.shortcutText).foregroundStyle(.secondary)
                                }
                            }
                            .toggleStyle(.checkbox)
                        }
                    }
                }
            }
            .formStyle(.grouped)
            .overlay { if sections.isEmpty { placeholder } }
            Divider()
            Text(footer)
                .font(.callout)
                .foregroundStyle(.secondary)
                .contentTransition(.numericText())
                .animation(.snappy, value: learnedCount)
                .padding(.vertical, 10)
        }
        .frame(width: 560, height: 560)
        .onAppear { refresh() }
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.didBecomeKeyNotification)) { _ in refresh() }
        // The user may be changing a shortcut elsewhere while this window stays open.
        .onReceive(NSWorkspace.shared.notificationCenter.publisher(for: NSWorkspace.didActivateApplicationNotification)) { _ in refresh() }
        .task(id: selection.app) { await readCommands() }
    }

    @ViewBuilder private var placeholder: some View {
        if selection.app != nil, !ClickAccess.isGranted {
            ContentUnavailableView {
                Label(localized("shortcuts.needsAccess"), systemImage: "lock")
            } description: {
                Text(localized("shortcuts.needsAccess.detail"))
            } actions: {
                Button(localized("general.allow")) { ClickAccess.request() }
            }
        } else if selection.app != nil, commands == nil {
            ProgressView()
        } else if query.isEmpty {
            ContentUnavailableView(localized("shortcuts.none"), systemImage: "keyboard")
        } else {
            ContentUnavailableView.search(text: query)
        }
    }

    private var catalog: TipCatalog { library.catalog }

    private func refresh() {
        library.update()
        unavailable = TrackpadSettings.current.unavailableTips
        apps = RunningApp.all
        if let app = selection.app, !apps.contains(app) { selection.app = nil }
        if selection.app != nil { Task { await readCommands() } }
    }

    private func readCommands() async {
        guard let app = selection.app, ClickAccess.isGranted else { return commands = nil }
        if commands != nil, app != commandsOwner { commands = nil }
        let result = await Self.read(app.pid)
        guard selection.app == app else { return }
        commandsOwner = app
        commands = result
    }
    @State private var commandsOwner: RunningApp?

    @concurrent private static func read(_ pid: pid_t) async -> AppCommands { MenuReader.commands(of: pid) }

    private var sections: [Section] {
        if selection.app != nil {
            return (commands?.groups ?? []).map { Section(id: "\($0.id)", title: $0.menu, tips: $0.tips) }
        }
        return catalog.groups.map { group in
            Section(id: group.id, title: localized("group.\(group.id)"), tips: group.tips.filter { !unavailable.contains($0.id) })
        }
    }

    private var matchingSections: [Section] {
        guard !query.isEmpty else { return sections.filter { !$0.tips.isEmpty } }
        return sections.compactMap { section in
            let tips = section.tips.filter { $0.title.localizedStandardContains(query) || $0.shortcutText.localizedStandardContains(query) }
            return tips.isEmpty ? nil : Section(id: section.id, title: section.title, tips: tips)
        }
    }

    private var learnedCount: Int { sections.flatMap(\.tips).count { isLearned($0) } }

    private var footer: String {
        String(format: localized("shortcuts.progress"), learnedCount, sections.map(\.tips.count).reduce(0, +))
    }

    private func isLearned(_ tip: Tip) -> Bool { !catalog.learnedIDs(for: tip).isDisjoint(with: preferences.learned) }

    private func learned(_ tip: Tip) -> Binding<Bool> {
        Binding {
            isLearned(tip)
        } set: { isOn in
            if isOn { preferences.learned.insert(tip.id) } else { preferences.learned.subtract(catalog.learnedIDs(for: tip)) }
        }
    }
}

/// AppKit's search field. SwiftUI only offers one inside a toolbar, which the tabs occupy here.
private struct SearchField: NSViewRepresentable {
    @Binding var text: String
    let prompt: String

    func makeNSView(context: Context) -> NSSearchField {
        let field = NSSearchField()
        field.placeholderString = prompt
        field.controlSize = .large
        field.delegate = context.coordinator
        return field
    }

    func updateNSView(_ field: NSSearchField, context: Context) {
        context.coordinator.text = $text
        if field.stringValue != text { field.stringValue = text }
    }

    func makeCoordinator() -> Coordinator { Coordinator(text: $text) }

    final class Coordinator: NSObject, NSSearchFieldDelegate {
        var text: Binding<String>
        init(text: Binding<String>) { self.text = text }
        func controlTextDidChange(_ notification: Notification) {
            guard let field = notification.object as? NSSearchField else { return }
            text.wrappedValue = field.stringValue
        }
    }
}
