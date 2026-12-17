import AppKit

/// An open app with windows, as listed in the Dock.
struct RunningApp: Identifiable, Hashable {
    let pid: pid_t
    let bundleID: String
    let name: String
    let icon: NSImage
    var id: pid_t { pid }

    init?(_ app: NSRunningApplication) {
        guard app.activationPolicy == .regular, let bundleID = app.bundleIdentifier, let name = app.localizedName,
              let icon = app.icon?.copy() as? NSImage else { return nil }
        icon.size = NSSize(width: 16, height: 16)
        self.pid = app.processIdentifier
        self.bundleID = bundleID
        self.name = name.trimmingCharacters(in: CharacterSet(charactersIn: "\u{200E}\u{200F}"))   // some names start with a direction mark
        self.icon = icon
    }

    static var all: [RunningApp] {
        NSWorkspace.shared.runningApplications.compactMap(RunningApp.init)
            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    static func == (a: RunningApp, b: RunningApp) -> Bool { a.pid == b.pid }
    func hash(into hasher: inout Hasher) { hasher.combine(pid) }
}
