import Foundation
import HintcapCore

final class Preferences {
    private enum Name {
        static let learned = "learned"
        static let sound = "soundEnabled"
        static let reminders = "remindersEnabled"
        static let interval = "reminderInterval"
        static let duration = "cardDuration"
        static func shown(_ tip: Tip) -> String { "shown." + tip.id }
    }

    private let defaults = UserDefaults.standard

    init() {
        defaults.register(defaults: [Name.sound: true, Name.reminders: true, Name.interval: 1800, Name.duration: 4.5])
    }

    var learned: Set<String> {
        get { Set(defaults.stringArray(forKey: Name.learned) ?? []) }
        set { defaults.set(newValue.sorted(), forKey: Name.learned) }
    }
    var soundEnabled: Bool {
        get { defaults.bool(forKey: Name.sound) }
        set { defaults.set(newValue, forKey: Name.sound) }
    }
    var remindersEnabled: Bool {
        get { defaults.bool(forKey: Name.reminders) }
        set { defaults.set(newValue, forKey: Name.reminders) }
    }
    var reminderInterval: TimeInterval { max(defaults.double(forKey: Name.interval), 10) }
    var cardDuration: TimeInterval { max(defaults.double(forKey: Name.duration), 1) }

    func timesShown(_ tip: Tip) -> Int { defaults.integer(forKey: Name.shown(tip)) }
    func countShown(_ tip: Tip) { defaults.set(timesShown(tip) + 1, forKey: Name.shown(tip)) }
}
