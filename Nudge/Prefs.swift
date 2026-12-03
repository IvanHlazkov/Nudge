import Foundation
import Combine

enum PanelPosition: String, CaseIterable {
    case desktop
    case onTop
}

enum AlertSound: String, CaseIterable {
    case standard
    case chime
    case schoolBell
    case softPop
    case sunrise
    case custom
    case silent
}

final class Prefs: ObservableObject {
    static let shared = Prefs()

    private let defaults = UserDefaults.standard
    var onChange: ((String) -> Void)?

    @Published var morningSummary: Bool { didSet { save(morningSummary, "morningSummary") } }
    @Published var sound: AlertSound { didSet { save(sound.rawValue, "sound") } }
    @Published var showNextInMenuBar: Bool { didSet { save(showNextInMenuBar, "showNextInMenuBar") } }
    @Published var spotDates: Bool { didSet { save(spotDates, "spotDates") } }
    @Published var use24h: Bool { didSet { save(use24h, "use24h") } }
    @Published var position: PanelPosition { didSet { save(position.rawValue, "position") } }
    @Published var opacity: Double { didSet { save(opacity, "opacity") } }
    @Published var hideOnClickAway: Bool { didSet { save(hideOnClickAway, "hideOnClickAway") } }
    @Published var openAtLogin: Bool {
        didSet {
            LoginItem.set(openAtLogin)
            save(openAtLogin, "openAtLogin")
        }
    }
    @Published var sendToReminders: Bool { didSet { save(sendToReminders, "sendToReminders") } }
    @Published var remindersListID: String { didSet { save(remindersListID, "remindersListID") } }
    @Published var lastSent: Date? { didSet { defaults.set(lastSent, forKey: "lastSent") } }
    /// File name (in the app's Library/Sounds) and display name of the user's own sound.
    @Published var customSoundFile: String { didSet { save(customSoundFile, "customSoundFile") } }
    @Published var customSoundTitle: String { didSet { save(customSoundTitle, "customSoundTitle") } }
    /// Calendar app sync.
    @Published var calendarSync: Bool { didSet { save(calendarSync, "calendarSyncOn") } }
    @Published var calendarWeeks: Int { didSet { save(calendarWeeks, "calendarWeeks") } }
    @Published var calendarLessons: Bool { didSet { save(calendarLessons, "calendarLessons") } }
    @Published var calendarBreaks: Bool { didSet { save(calendarBreaks, "calendarBreaks") } }
    @Published var calendarReminders: Bool { didSet { save(calendarReminders, "calendarReminders") } }
    @Published var calendarID: String { didSet { save(calendarID, "calendarID") } }

    private init() {
        defaults.register(defaults: [
            "morningSummary": true,
            "sound": AlertSound.sunrise.rawValue,
            "showNextInMenuBar": true,
            "spotDates": true,
            "use24h": false,
            "position": PanelPosition.desktop.rawValue,
            "opacity": 0.86,
            "hideOnClickAway": true,
            "openAtLogin": true,
            "sendToReminders": false,
            "remindersListID": "",
            "customSoundFile": "",
            "customSoundTitle": "",
            "calendarSyncOn": true,
            "calendarWeeks": 2,
            "calendarLessons": true,
            "calendarBreaks": false,
            "calendarReminders": true,
            "calendarID": ""
        ])
        morningSummary = defaults.bool(forKey: "morningSummary")
        sound = AlertSound(rawValue: defaults.string(forKey: "sound") ?? "") ?? .standard
        showNextInMenuBar = defaults.bool(forKey: "showNextInMenuBar")
        spotDates = defaults.bool(forKey: "spotDates")
        use24h = defaults.bool(forKey: "use24h")
        position = PanelPosition(rawValue: defaults.string(forKey: "position") ?? "") ?? .desktop
        opacity = defaults.double(forKey: "opacity")
        hideOnClickAway = defaults.bool(forKey: "hideOnClickAway")
        openAtLogin = defaults.bool(forKey: "openAtLogin")
        sendToReminders = defaults.bool(forKey: "sendToReminders")
        remindersListID = defaults.string(forKey: "remindersListID") ?? ""
        lastSent = defaults.object(forKey: "lastSent") as? Date
        customSoundFile = defaults.string(forKey: "customSoundFile") ?? ""
        customSoundTitle = defaults.string(forKey: "customSoundTitle") ?? ""
        calendarSync = defaults.bool(forKey: "calendarSyncOn")
        calendarWeeks = max(1, defaults.integer(forKey: "calendarWeeks"))
        calendarLessons = defaults.bool(forKey: "calendarLessons")
        calendarBreaks = defaults.bool(forKey: "calendarBreaks")
        calendarReminders = defaults.bool(forKey: "calendarReminders")
        calendarID = defaults.string(forKey: "calendarID") ?? ""
    }

    private func save(_ value: Any, _ key: String) {
        defaults.set(value, forKey: key)
        onChange?(key)
    }
}
