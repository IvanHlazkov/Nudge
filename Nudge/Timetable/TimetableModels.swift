import Foundation

/// How the school timetable repeats.
enum CycleType: String, Codable, CaseIterable {
    case weekly      // same week every week
    case weekAB      // Week A / Week B alternate
    case rotation    // N-day rotation that only counts school days
}

enum SlotKind: String, Codable, CaseIterable {
    case lesson
    case registration
    case breakTime
    case lunch
    case other

    var label: String {
        switch self {
        case .lesson: return "Lesson"
        case .registration: return "Registration"
        case .breakTime: return "Break"
        case .lunch: return "Lunch"
        case .other: return "Other"
        }
    }

    /// Breaks and lunch are "gaps" between lessons.
    var isBreak: Bool { self == .breakTime || self == .lunch }
}

/// One block of time in a bell schedule. Times are minutes from midnight.
struct Slot: Identifiable, Codable, Equatable {
    var id = UUID()
    var kind: SlotKind
    var name: String
    var start: Int
    var end: Int
}

/// A named set of period/break times, e.g. "Normal" or "Short Wednesday".
struct BellSchedule: Identifiable, Codable, Equatable {
    var id = UUID()
    var name: String
    var slots: [Slot]

    var sortedSlots: [Slot] { slots.sorted { $0.start < $1.start } }
}

struct Subject: Identifiable, Codable, Equatable {
    var id = UUID()
    var name: String
    var colorHex: String
    var defaultRoom: String = ""
    var defaultTeacher: String = ""
    /// Bell icon in Subjects: false mutes this subject's lesson alerts.
    var alertsOn = true
    /// Online lesson link (Zoom, Teams, Meet…). Used when "I study online" is on.
    var link: String = ""
}

/// What happens in one lesson slot on one cycle day. Empty strings fall back to the subject's defaults.
struct Lesson: Codable, Equatable {
    var subjectID: UUID?
    var room: String = ""
    var teacher: String = ""
    var note: String = ""
    /// Overrides the subject's link for this one lesson.
    var link: String = ""
}

/// One day of the cycle ("Monday", "Week B · Tuesday", "Day 4").
struct CycleDay: Identifiable, Codable, Equatable {
    var id = UUID()
    /// Stable key: "w2" (weekly, Monday), "A2"/"B2" (week A/B), "r0" (rotation day 1).
    var key: String
    var bellScheduleID: UUID?
    /// Keyed by `Slot.id.uuidString`. A lesson slot without an entry is a free period.
    var lessons: [String: Lesson] = [:]
}

struct Holiday: Identifiable, Codable, Equatable {
    var id = UUID()
    var name: String
    var start: Date
    var end: Date
}

struct TimetableAlerts: Codable, Equatable {
    /// Minutes before a lesson starts. 0 means "when it starts".
    var leadMinutes = 5
    var alertAtStart = false
    var remindFreePeriods = false
    var beforeBreakEnds = false
    var breakLeadMinutes = 3
    var showRoom = true
    var showTeacher = true
    var showNote = true
    var morningFirstLesson = false
    var morningTime = 7 * 60 + 30
    var eveningTomorrow = false
    var eveningTime = 20 * 60
    var sound: AlertSound = .sunrise
    /// Motivational quote before the first lesson of each school day.
    var morningQuote = true
    var quoteLeadMinutes = 10
    /// Quote after the last lesson on Fridays.
    var fridayQuote = true
    /// Quote after the last lesson before a holiday.
    var holidayQuote = true
}

struct TimetableConfig: Codable, Equatable {
    var enabled = false
    var cycle: CycleType = .weekly
    var rotationLength = 6
    /// The cycle position on `anchorDate`: 0 = Week A / 1 = Week B, or the rotation index (0-based)
    /// of the first school day on or after `anchorDate`.
    var anchorDate = Calendar.current.startOfDay(for: Date())
    var anchorIndex = 0
    /// Calendar weekdays (1 = Sunday … 7 = Saturday).
    var schoolWeekdays: Set<Int> = [2, 3, 4, 5, 6]
    var bellSchedules: [BellSchedule] = []
    var days: [CycleDay] = []
    var subjects: [Subject] = []
    var holidays: [Holiday] = []
    var alerts = TimetableAlerts()
    /// "I study online": lessons can have a link, and the app shows a Join button.
    var studyOnline = false

    func schedule(_ id: UUID?) -> BellSchedule? {
        bellSchedules.first { $0.id == id } ?? bellSchedules.first
    }

    func subject(_ id: UUID?) -> Subject? {
        guard let id else { return nil }
        return subjects.first { $0.id == id }
    }

    static func makeDefault() -> TimetableConfig {
        func t(_ h: Int, _ m: Int) -> Int { h * 60 + m }
        let normal = BellSchedule(name: "Normal", slots: [
            Slot(kind: .registration, name: "Registration", start: t(8, 40), end: t(8, 50)),
            Slot(kind: .lesson, name: "Period 1", start: t(8, 50), end: t(9, 40)),
            Slot(kind: .lesson, name: "Period 2", start: t(9, 40), end: t(10, 30)),
            Slot(kind: .breakTime, name: "Break", start: t(10, 30), end: t(10, 50)),
            Slot(kind: .lesson, name: "Period 3", start: t(10, 50), end: t(11, 40)),
            Slot(kind: .lesson, name: "Period 4", start: t(11, 40), end: t(12, 30)),
            Slot(kind: .lunch, name: "Lunch", start: t(12, 30), end: t(13, 20)),
            Slot(kind: .lesson, name: "Period 5", start: t(13, 20), end: t(14, 10)),
            Slot(kind: .lesson, name: "Period 6", start: t(14, 10), end: t(15, 0))
        ])
        var config = TimetableConfig()
        config.bellSchedules = [normal]
        return config
    }
}

// MARK: - Codable for Set<Int> stored as a sorted array (stable JSON)

extension TimetableConfig {
    enum CodingKeys: String, CodingKey {
        case enabled, cycle, rotationLength, anchorDate, anchorIndex, schoolWeekdays
        case bellSchedules, days, subjects, holidays, alerts, studyOnline
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = TimetableConfig()
        enabled = try c.decodeIfPresent(Bool.self, forKey: .enabled) ?? d.enabled
        cycle = try c.decodeIfPresent(CycleType.self, forKey: .cycle) ?? d.cycle
        rotationLength = try c.decodeIfPresent(Int.self, forKey: .rotationLength) ?? d.rotationLength
        anchorDate = try c.decodeIfPresent(Date.self, forKey: .anchorDate) ?? d.anchorDate
        anchorIndex = try c.decodeIfPresent(Int.self, forKey: .anchorIndex) ?? d.anchorIndex
        schoolWeekdays = Set(try c.decodeIfPresent([Int].self, forKey: .schoolWeekdays) ?? Array(d.schoolWeekdays))
        bellSchedules = try c.decodeIfPresent([BellSchedule].self, forKey: .bellSchedules) ?? []
        days = try c.decodeIfPresent([CycleDay].self, forKey: .days) ?? []
        subjects = try c.decodeIfPresent([Subject].self, forKey: .subjects) ?? []
        holidays = try c.decodeIfPresent([Holiday].self, forKey: .holidays) ?? []
        alerts = try c.decodeIfPresent(TimetableAlerts.self, forKey: .alerts) ?? d.alerts
        studyOnline = try c.decodeIfPresent(Bool.self, forKey: .studyOnline) ?? d.studyOnline
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(enabled, forKey: .enabled)
        try c.encode(cycle, forKey: .cycle)
        try c.encode(rotationLength, forKey: .rotationLength)
        try c.encode(anchorDate, forKey: .anchorDate)
        try c.encode(anchorIndex, forKey: .anchorIndex)
        try c.encode(schoolWeekdays.sorted(), forKey: .schoolWeekdays)
        try c.encode(bellSchedules, forKey: .bellSchedules)
        try c.encode(days, forKey: .days)
        try c.encode(subjects, forKey: .subjects)
        try c.encode(holidays, forKey: .holidays)
        try c.encode(alerts, forKey: .alerts)
        try c.encode(studyOnline, forKey: .studyOnline)
    }
}

extension AlertSound: Codable {
    /// Unknown sounds (from a newer or older Nudge) fall back to the default.
    init(from decoder: Decoder) throws {
        self = AlertSound(rawValue: try decoder.singleValueContainer().decode(String.self)) ?? .standard
    }
}

// Tolerant decoding: fields added in later versions get their defaults.
extension Subject {
    enum CodingKeys: String, CodingKey { case id, name, colorHex, defaultRoom, defaultTeacher, alertsOn, link }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        name = try c.decodeIfPresent(String.self, forKey: .name) ?? ""
        colorHex = try c.decodeIfPresent(String.self, forKey: .colorHex) ?? "#FF9B5C"
        defaultRoom = try c.decodeIfPresent(String.self, forKey: .defaultRoom) ?? ""
        defaultTeacher = try c.decodeIfPresent(String.self, forKey: .defaultTeacher) ?? ""
        alertsOn = try c.decodeIfPresent(Bool.self, forKey: .alertsOn) ?? true
        link = try c.decodeIfPresent(String.self, forKey: .link) ?? ""
    }
}

extension Lesson {
    enum CodingKeys: String, CodingKey { case subjectID, room, teacher, note, link }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        subjectID = try c.decodeIfPresent(UUID.self, forKey: .subjectID)
        room = try c.decodeIfPresent(String.self, forKey: .room) ?? ""
        teacher = try c.decodeIfPresent(String.self, forKey: .teacher) ?? ""
        note = try c.decodeIfPresent(String.self, forKey: .note) ?? ""
        link = try c.decodeIfPresent(String.self, forKey: .link) ?? ""
    }
}

extension TimetableAlerts {
    enum CodingKeys: String, CodingKey {
        case leadMinutes, alertAtStart, remindFreePeriods, beforeBreakEnds, breakLeadMinutes
        case showRoom, showTeacher, showNote, morningFirstLesson, morningTime, eveningTomorrow, eveningTime
        case sound, morningQuote, quoteLeadMinutes, fridayQuote, holidayQuote
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = TimetableAlerts()
        func v<T: Decodable>(_ k: CodingKeys, _ fallback: T) throws -> T {
            try c.decodeIfPresent(T.self, forKey: k) ?? fallback
        }
        leadMinutes = try v(.leadMinutes, d.leadMinutes)
        alertAtStart = try v(.alertAtStart, d.alertAtStart)
        remindFreePeriods = try v(.remindFreePeriods, d.remindFreePeriods)
        beforeBreakEnds = try v(.beforeBreakEnds, d.beforeBreakEnds)
        breakLeadMinutes = try v(.breakLeadMinutes, d.breakLeadMinutes)
        showRoom = try v(.showRoom, d.showRoom)
        showTeacher = try v(.showTeacher, d.showTeacher)
        showNote = try v(.showNote, d.showNote)
        morningFirstLesson = try v(.morningFirstLesson, d.morningFirstLesson)
        morningTime = try v(.morningTime, d.morningTime)
        eveningTomorrow = try v(.eveningTomorrow, d.eveningTomorrow)
        eveningTime = try v(.eveningTime, d.eveningTime)
        sound = try v(.sound, d.sound)
        morningQuote = try v(.morningQuote, d.morningQuote)
        quoteLeadMinutes = try v(.quoteLeadMinutes, d.quoteLeadMinutes)
        fridayQuote = try v(.fridayQuote, d.fridayQuote)
        holidayQuote = try v(.holidayQuote, d.holidayQuote)
    }
}
