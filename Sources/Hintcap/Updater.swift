import AppKit
import HintcapCore
import Observation

/// Looks for a newer release once a day and installs it while the user is away, or right away when asked.
@Observable final class Updater {
    enum State: Equatable { case idle, checking, available(Release), installing }
    private(set) var state = State.idle
    /// The version that is running.
    let current = UpdateInstaller.version(of: Bundle.main.bundleURL)
    var available: Release? { if case .available(let release) = state { release } else { nil } }

    private let preferences: Preferences
    @ObservationIgnored private let activity = NSBackgroundActivityScheduler(identifier: "io.github.atiarch.hintcap.update-check")
    @ObservationIgnored private var waiting: Task<Void, Never>?

    /// HINTCAP_RELEASE_URL points a test run at another release. What it offers must still pass every check.
    private let latestRelease = ProcessInfo.processInfo.environment["HINTCAP_RELEASE_URL"].flatMap(URL.init(string:))
        ?? URL(string: "https://api.github.com/repos/atiarch/hintcap/releases/latest")!

    init(preferences: Preferences) { self.preferences = preferences }

    /// Ad hoc builds have no lasting identity to compare an update with, so they can't update themselves.
    let isSupported = UpdateInstaller.hasStableSignature

    func start() {
        guard isSupported else { return }
        Task { await checkAutomatically() }
        // The system picks a good moment for this, to save power.
        activity.interval = 24 * 60 * 60
        activity.repeats = true
        activity.schedule { [weak self] completion in
            Task { @MainActor in
                await self?.checkAutomatically()
                completion(.finished)
            }
        }
    }

    func checkAutomatically() async {
        guard preferences.automaticUpdates else { waiting?.cancel(); return }
        await check()
        if case .available = state { installWhenAway() }
    }

    func check() async {
        guard state != .installing, state != .checking else { return }
        state = .checking
        var request = URLRequest(url: latestRelease, cachePolicy: .reloadIgnoringLocalCacheData)
        request.setValue("Hintcap", forHTTPHeaderField: "User-Agent")
        guard let (data, _) = try? await URLSession.shared.data(for: request), let release = Release(json: data), let current
        else {
            state = .idle
            return log.info("no release information")
        }
        state = release.version > current ? .available(release) : .idle
        log.info("latest release \(release.version.description, privacy: .public), running \(current.description, privacy: .public)")
    }

    /// Replacing the app restarts it, so do it when nobody is looking.
    private func installWhenAway() {
        waiting?.cancel()
        waiting = Task {
            while UserActivity.idleTime < preferences.updateIdleTime || NSApp.windows.contains(where: { $0.isVisible && $0.styleMask.contains(.titled) }) {
                do { try await Task.sleep(for: .seconds(30), tolerance: .seconds(10)) } catch { return }
            }
            guard preferences.automaticUpdates, !Task.isCancelled else { return }
            await install(quietly: true)
        }
    }

    /// - Parameter quietly: Leaves errors to the next daily check instead of showing them.
    func install(quietly: Bool = false) async {
        guard case .available(let release) = state else { return }
        state = .installing
        do {
            try await UpdateInstaller.install(release, over: Bundle.main.bundleURL)
            log.info("installed \(release.version.description, privacy: .public)")
            let configuration = NSWorkspace.OpenConfiguration()
            configuration.createsNewApplicationInstance = true
            configuration.activates = false
            _ = try await NSWorkspace.shared.openApplication(at: Bundle.main.bundleURL, configuration: configuration)
            NSApp.terminate(nil)
        } catch {
            log.error("update failed: \(String(describing: error), privacy: .public)")
            state = .available(release)
            guard !quietly else { return }
            let alert = NSAlert()
            alert.messageText = localized("update.failed")
            alert.informativeText = localized((error as? UpdateInstaller.Failure) == .untrusted ? "update.untrusted" : "update.tryAgain")
            NSApp.activate(ignoringOtherApps: true)
            alert.runModal()
        }
    }
}
