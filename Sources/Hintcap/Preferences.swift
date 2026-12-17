import Foundation
import HintcapCore
import Observation

/// The user's choices. Observable, so the window and the menu always show the same thing.
@Observable final class Preferences {
    private enum Name {
        static let learned = "learned"
        static let mutedApps = "mutedApps"
        static let sound = "soundEnabled"
        static let reminders = "remindersEnabled"
        static let automaticUpdates = "automaticUpdates"
        static let interval = "reminderInterval"
        static let duration = "cardDuration"
        static let updateIdle = "updateIdleTime"
        static let welcomed = "hasWelcomed"
        static func shown(_ tip: Tip) -> String { "shown." + tip.id }
    }

    @ObservationIgnored private let defaults = UserDefaults.standard

    var learned: Set<String> { didSet { defaults.set(learned.sorted(), forKey: Name.learned) } }
    /// Bundle identifiers of apps in which Hintcap stays quiet.
    var mutedApps: Set<String> { didSet { defaults.set(mutedApps.sorted(), forKey: Name.mutedApps) } }
    var soundEnabled: Bool { didSet { defaults.set(soundEnabled, forKey: Name.sound) } }
    var remindersEnabled: Bool { didSet { defaults.set(remindersEnabled, forKey: Name.reminders) } }
    var automaticUpdates: Bool { didSet { defaults.set(automaticUpdates, forKey: Name.automaticUpdates) } }

    init() {
        defaults.register(defaults: [Name.sound: true, Name.reminders: true, Name.automaticUpdates: true, Name.interval: 1800, Name.duration: 4.5, Name.updateIdle: 300])
        learned = Set(defaults.stringArray(forKey: Name.learned) ?? [])
        mutedApps = Set(defaults.stringArray(forKey: Name.mutedApps) ?? [])
        soundEnabled = defaults.bool(forKey: Name.sound)
        remindersEnabled = defaults.bool(forKey: Name.reminders)
        automaticUpdates = defaults.bool(forKey: Name.automaticUpdates)
    }

    var reminderInterval: TimeInterval { max(defaults.double(forKey: Name.interval), 10) }
    var cardDuration: TimeInterval { max(defaults.double(forKey: Name.duration), 1) }

    /// How long the user must be away before an update is installed.
    var updateIdleTime: TimeInterval { defaults.double(forKey: Name.updateIdle) }

    var hasWelcomed: Bool {
        get { defaults.bool(forKey: Name.welcomed) }
        set { defaults.set(newValue, forKey: Name.welcomed) }
    }

    func timesShown(_ tip: Tip) -> Int { defaults.integer(forKey: Name.shown(tip)) }
    func countShown(_ tip: Tip) { defaults.set(timesShown(tip) + 1, forKey: Name.shown(tip)) }
}
