import Foundation

/// One concrete slot on one concrete date.
struct Occurrence: Identifiable, Equatable {
    var id: String { "\(dayKey)-\(slot.id.uuidString)-\(Int(start.timeIntervalSince1970))" }
    let dayKey: String
    let slot: Slot
    let lesson: Lesson?
    let subject: Subject?
    let start: Date
    let end: Date

    var isLesson: Bool { slot.kind == .lesson }
    var isFree: Bool { isLesson && subject == nil }

    /// "Maths", "Free period", "Break", …
    var title: String {
        if let subject { return subject.name }
        if isLesson { return "Free period" }
        return slot.name
    }

    var room: String { pick(lesson?.room, subject?.defaultRoom) }
    var teacher: String { pick(lesson?.teacher, subject?.defaultTeacher) }
    var note: String { lesson?.note.trimmingCharacters(in: .whitespaces) ?? "" }
    var colorHex: String? { subject?.colorHex }
    var link: String { pick(lesson?.link, subject?.link) }

    /// The lesson link as a URL ("zoom.us/j/1" gets https:// added).
    var joinURL: URL? {
        let s = link
        guard !s.isEmpty, !s.contains(" ") else { return nil }
        let full = s.contains("://") ? s : "https://" + s
        guard let url = URL(string: full), url.host != nil else { return nil }
        return url
    }

    private func pick(_ a: String?, _ b: String?) -> String {
        let a = a?.trimmingCharacters(in: .whitespaces) ?? ""
        return a.isEmpty ? (b?.trimmingCharacters(in: .whitespaces) ?? "") : a
    }
}

struct SlotIssue: Equatable {
    let slotID: UUID
    let message: String
}

struct TimetableEngine {
    let config: TimetableConfig
    var cal = Calendar.current

    static let weekdayNames = ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"]
    /// Monday-first display order.
    static let weekdayOrder = [2, 3, 4, 5, 6, 7, 1]

    // MARK: School days

    func isHoliday(_ date: Date) -> Bool {
        let d = cal.startOfDay(for: date)
        return config.holidays.contains { h in
            let s = cal.startOfDay(for: min(h.start, h.end))
            let e = cal.startOfDay(for: max(h.start, h.end))
            return d >= s && d <= e
        }
    }

    /// A school day whose next school day comes only after a holiday.
    func isLastDayBeforeHoliday(_ date: Date) -> Bool {
        guard isSchoolDay(date) else { return false }
        for k in 1...30 {
            guard let d = cal.date(byAdding: .day, value: k, to: cal.startOfDay(for: date)) else { return false }
            if isHoliday(d) { return true }
            if isSchoolDay(d) { return false }
        }
        return false
    }

    func isSchoolDay(_ date: Date) -> Bool {
        config.schoolWeekdays.contains(cal.component(.weekday, from: date)) && !isHoliday(date)
    }

    // MARK: Cycle position

    /// 0 = Week A, 1 = Week B.
    func weekIndex(for date: Date) -> Int {
        guard let a = cal.dateInterval(of: .weekOfYear, for: config.anchorDate)?.start,
              let b = cal.dateInterval(of: .weekOfYear, for: date)?.start else { return 0 }
        let days = cal.dateComponents([.day], from: a, to: b).day ?? 0
        let weeks = Int((Double(days) / 7).rounded())
        return mod(config.anchorIndex + weeks, 2)
    }

    /// Rotation index (0-based) for a school day. Only school days advance the count.
    func rotationIndex(for date: Date) -> Int {
        let anchor = cal.startOfDay(for: config.anchorDate)
        let target = cal.startOfDay(for: date)
        var count = 0
        if target >= anchor {
            var d = anchor
            var guardSteps = 0
            while d < target && guardSteps < 4000 {
                if isSchoolDay(d) { count += 1 }
                d = cal.date(byAdding: .day, value: 1, to: d) ?? target
                guardSteps += 1
            }
        } else {
            var d = target
            var guardSteps = 0
            while d < anchor && guardSteps < 4000 {
                if isSchoolDay(d) { count -= 1 }
                d = cal.date(byAdding: .day, value: 1, to: d) ?? anchor
                guardSteps += 1
            }
        }
        return mod(config.anchorIndex + count, max(1, config.rotationLength))
    }

    /// The cycle-day key for a date, or nil when there's no school.
    func dayKey(for date: Date) -> String? {
        guard isSchoolDay(date) else { return nil }
        let wd = cal.component(.weekday, from: date)
        switch config.cycle {
        case .weekly: return "w\(wd)"
        case .weekAB: return (weekIndex(for: date) == 0 ? "A" : "B") + "\(wd)"
        case .rotation: return "r\(rotationIndex(for: date))"
        }
    }

    /// Every cycle day the current setup needs, in display order.
    func expectedKeys() -> [String] {
        let weekdays = Self.weekdayOrder.filter { config.schoolWeekdays.contains($0) }
        switch config.cycle {
        case .weekly: return weekdays.map { "w\($0)" }
        case .weekAB: return weekdays.map { "A\($0)" } + weekdays.map { "B\($0)" }
        case .rotation: return (0..<max(1, config.rotationLength)).map { "r\($0)" }
        }
    }

    func label(for key: String) -> String {
        guard let first = key.first, let n = Int(key.dropFirst()) else { return key }
        switch first {
        case "w": return Self.weekdayNames[safe: n - 1] ?? key
        case "A", "B": return "Week \(first) · " + (Self.weekdayNames[safe: n - 1] ?? "")
        case "r": return "Day \(n + 1)"
        default: return key
        }
    }

    func cycleDay(for key: String) -> CycleDay? {
        config.days.first { $0.key == key }
    }

    // MARK: Occurrences

    func occurrences(on date: Date) -> [Occurrence] {
        guard let key = dayKey(for: date) else { return [] }
        let day = cycleDay(for: key)
        guard let schedule = config.schedule(day?.bellScheduleID) else { return [] }
        let base = cal.startOfDay(for: date)
        return schedule.sortedSlots.compactMap { slot in
            guard let start = cal.date(byAdding: .minute, value: slot.start, to: base),
                  let end = cal.date(byAdding: .minute, value: slot.end, to: base),
                  end > start else { return nil }
            let lesson = slot.kind == .lesson ? day?.lessons[slot.id.uuidString] : nil
            return Occurrence(dayKey: key, slot: slot, lesson: lesson,
                              subject: config.subject(lesson?.subjectID), start: start, end: end)
        }
    }

    func current(at now: Date = Date()) -> Occurrence? {
        occurrences(on: now).first { $0.start <= now && now < $0.end }
    }

    /// The next lesson that hasn't started yet, looking up to `days` days ahead.
    func nextLesson(after now: Date = Date(), includeFree: Bool = false, days: Int = 14) -> Occurrence? {
        let today = cal.startOfDay(for: now)
        for offset in 0...days {
            guard let d = cal.date(byAdding: .day, value: offset, to: today) else { continue }
            if let o = occurrences(on: d).first(where: {
                $0.start > now && $0.isLesson && (includeFree || !$0.isFree)
            }) { return o }
        }
        return nil
    }

    // MARK: Validation

    func validate(_ schedule: BellSchedule) -> [SlotIssue] {
        var issues: [SlotIssue] = []
        let sorted = schedule.sortedSlots
        for (i, slot) in sorted.enumerated() {
            if slot.end <= slot.start {
                issues.append(SlotIssue(slotID: slot.id, message: "Ends before it starts"))
            }
            if i > 0, sorted[i - 1].end > slot.start {
                issues.append(SlotIssue(slotID: slot.id, message: "Overlaps \(sorted[i - 1].name)"))
            }
        }
        return issues
    }

    private func mod(_ a: Int, _ n: Int) -> Int { ((a % n) + n) % n }
}

extension Array {
    subscript(safe index: Int) -> Element? {
        indices.contains(index) ? self[index] : nil
    }
}

enum Minutes {
    static func date(_ minutes: Int, on day: Date = Date()) -> Date {
        let cal = Calendar.current
        return cal.date(byAdding: .minute, value: minutes, to: cal.startOfDay(for: day)) ?? day
    }

    static func from(_ date: Date) -> Int {
        let c = Calendar.current.dateComponents([.hour, .minute], from: date)
        return (c.hour ?? 0) * 60 + (c.minute ?? 0)
    }
}
