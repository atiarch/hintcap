import Foundation
import HintcapCore
import Observation

/// The user's choices. Observable, so the window and the menu always show the same thing.
@Observable final class Preferences {
    private enum Name {
        static let learned = "learned"
        static let habits = "habits"
        static let mutedApps = "mutedApps"
        static let clicks = "clickHintsEnabled"
        static let hoverDelay = "hoverDelay"
        static let missionControl = "missionControlHintsEnabled"
        static let windows = "windowHintsEnabled"
        static let reminderInterval = "reminderInterval"
        static let frequency = "frequency"
        static let position = "cardPosition"
        static let size = "cardSize"
        static let duration = "cardDuration"
        static let sound = "soundEnabled"
        static let learnsFromKeyboard = "learnsFromKeyboard"
        static let automaticUpdates = "automaticUpdates"
        static let updateIdle = "updateIdleTime"
        static let welcomed = "hasWelcomed"
        static let seenVersion = "seenVersion"
        static let shownPrefix = "shown."
    }

    @ObservationIgnored private let defaults = UserDefaults.standard

    private(set) var learned: Set<String> { didSet { defaults.set(learned.sorted(), forKey: Name.learned) } }
    var habits: Habits { didSet { defaults.set(try? JSONEncoder().encode(habits), forKey: Name.habits) } }
    /// Bundle identifiers of apps in which Hintcap stays quiet.
    var mutedApps: Set<String> { didSet { defaults.set(mutedApps.sorted(), forKey: Name.mutedApps) } }

    // When hints appear
    var clickHintsEnabled: Bool { didSet { defaults.set(clickHintsEnabled, forKey: Name.clicks) } }
    /// How long the pointer must rest on something to get a hint before the click. 0 turns this off.
    var hoverDelay: TimeInterval { didSet { defaults.set(hoverDelay, forKey: Name.hoverDelay) } }
    var missionControlHintsEnabled: Bool { didSet { defaults.set(missionControlHintsEnabled, forKey: Name.missionControl) } }
    var windowHintsEnabled: Bool { didSet { defaults.set(windowHintsEnabled, forKey: Name.windows) } }
    /// 0 turns reminders off.
    var reminderInterval: TimeInterval { didSet { defaults.set(reminderInterval, forKey: Name.reminderInterval) } }
    var frequency: HintFrequency { didSet { defaults.set(frequency.rawValue, forKey: Name.frequency) } }

    // The card
    var cardPosition: CardPosition { didSet { defaults.set(cardPosition.rawValue, forKey: Name.position) } }
    var cardSize: CardSize { didSet { defaults.set(cardSize.rawValue, forKey: Name.size) } }
    var cardDuration: TimeInterval { didSet { defaults.set(cardDuration, forKey: Name.duration) } }
    var soundEnabled: Bool { didSet { defaults.set(soundEnabled, forKey: Name.sound) } }

    var learnsFromKeyboard: Bool { didSet { defaults.set(learnsFromKeyboard, forKey: Name.learnsFromKeyboard) } }
    var automaticUpdates: Bool { didSet { defaults.set(automaticUpdates, forKey: Name.automaticUpdates) } }

    init() {
        defaults.register(defaults: [
            Name.clicks: true, Name.hoverDelay: 0.5, Name.missionControl: true, Name.windows: true, Name.reminderInterval: 1800,
            Name.duration: 5, Name.sound: true, Name.learnsFromKeyboard: true, Name.automaticUpdates: true, Name.updateIdle: 300,
        ])
        learned = Set(defaults.stringArray(forKey: Name.learned) ?? [])
        habits = defaults.data(forKey: Name.habits).flatMap { try? JSONDecoder().decode(Habits.self, from: $0) } ?? Habits()
        mutedApps = Set(defaults.stringArray(forKey: Name.mutedApps) ?? [])
        clickHintsEnabled = defaults.bool(forKey: Name.clicks)
        hoverDelay = defaults.double(forKey: Name.hoverDelay)
        missionControlHintsEnabled = defaults.bool(forKey: Name.missionControl)
        windowHintsEnabled = defaults.bool(forKey: Name.windows)
        reminderInterval = defaults.double(forKey: Name.reminderInterval)
        frequency = defaults.string(forKey: Name.frequency).flatMap(HintFrequency.init) ?? .normal
        cardPosition = defaults.string(forKey: Name.position).flatMap(CardPosition.init) ?? .pointer
        cardSize = defaults.string(forKey: Name.size).flatMap(CardSize.init) ?? .small
        cardDuration = max(defaults.double(forKey: Name.duration), 1)
        soundEnabled = defaults.bool(forKey: Name.sound)
        learnsFromKeyboard = defaults.bool(forKey: Name.learnsFromKeyboard)
        automaticUpdates = defaults.bool(forKey: Name.automaticUpdates)
    }

    // MARK: Progress

    /// What the user marked as learned, and what they have been seen doing by keyboard.
    var known: Set<String> { learnsFromKeyboard ? learned.union(habits.mastered()) : learned }

    func setLearned(_ tips: Set<String>, _ isLearned: Bool) {
        if isLearned { return learned.formUnion(tips) }
        learned.subtract(tips)
        habits.forgetKeyboard(tips)
    }

    func resetProgress() {
        learned = []
        habits = Habits()
        for key in defaults.dictionaryRepresentation().keys where key.hasPrefix(Name.shownPrefix) { defaults.removeObject(forKey: key) }
    }

    func timesShown(_ tip: Tip) -> Int { defaults.integer(forKey: Name.shownPrefix + tip.id) }
    func countShown(_ tip: Tip) { defaults.set(timesShown(tip) + 1, forKey: Name.shownPrefix + tip.id) }

    // MARK: Other

    /// How long the user must be away before an update is installed.
    var updateIdleTime: TimeInterval { defaults.double(forKey: Name.updateIdle) }

    /// The version whose changes the user knows about.
    var seenVersion: String? {
        get { defaults.string(forKey: Name.seenVersion) }
        set { defaults.set(newValue, forKey: Name.seenVersion) }
    }

    var hasWelcomed: Bool {
        get { defaults.bool(forKey: Name.welcomed) }
        set { defaults.set(newValue, forKey: Name.welcomed) }
    }
}
