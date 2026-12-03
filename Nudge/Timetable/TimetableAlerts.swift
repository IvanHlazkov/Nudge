import Foundation
import UserNotifications

/// Turns the timetable into a rolling window of notification requests.
enum TimetableAlertBuilder {
    static let idPrefix = "tt-"

    private struct Pending {
        let fire: Date
        let id: String
        let title: String
        let body: String
    }

    static func requests(config: TimetableConfig,
                         use24h: Bool,
                         categoryID: String,
                         limit: Int,
                         now: Date = Date()) -> [UNNotificationRequest] {
        guard config.enabled, limit > 0 else { return [] }
        let engine = TimetableEngine(config: config)
        let cal = Calendar.current
        let a = config.alerts
        let today = cal.startOfDay(for: now)
        func time(_ d: Date) -> String { Fmt.time(d, use24h: use24h) }

        var pending: [Pending] = []

        // Look a week ahead; the budget cut below keeps only the soonest ones.
        for offset in 0..<8 {
            guard let day = cal.date(byAdding: .day, value: offset, to: today) else { continue }
            let occ = engine.occurrences(on: day)
            let lessons = occ.filter { $0.isLesson && !$0.isFree }

            // Morning: first lesson of the day.
            if a.morningFirstLesson, let first = lessons.first {
                let fire = Minutes.date(a.morningTime, on: day)
                if fire < first.start {
                    pending.append(Pending(
                        fire: fire, id: "morning-\(offset)",
                        title: "Today · \(lessons.count) lesson\(lessons.count == 1 ? "" : "s")",
                        body: "First: \(first.title) at \(time(first.start))" + bringList(lessons, a)))
                }
            }

            // Evening: tomorrow's lessons.
            if a.eveningTomorrow,
               let tomorrow = cal.date(byAdding: .day, value: 1, to: day) {
                let next = engine.occurrences(on: tomorrow).filter { $0.isLesson && !$0.isFree }
                if let first = next.first {
                    pending.append(Pending(
                        fire: Minutes.date(a.eveningTime, on: day), id: "evening-\(offset)",
                        title: "Tomorrow · first \(first.title) at \(time(first.start))",
                        body: next.map(\.title).joined(separator: ", ") + bringList(next, a)))
                }
            }

            // Motivational quotes.
            let allLessons = occ.filter(\.isLesson)
            if a.morningQuote, let first = lessons.first ?? allLessons.first {
                pending.append(Pending(
                    fire: first.start.addingTimeInterval(-Double(a.quoteLeadMinutes) * 60),
                    id: "quote-morning-\(offset)",
                    title: "Good morning ☀️",
                    body: Quotes.morning(for: day)))
            }
            if let last = lessons.last ?? allLessons.last {
                if a.holidayQuote && engine.isLastDayBeforeHoliday(day) {
                    pending.append(Pending(fire: last.end, id: "quote-holiday-\(offset)",
                                           title: "Happy holidays! 🎉", body: Quotes.holiday(for: day)))
                } else if a.fridayQuote && cal.component(.weekday, from: day) == 6 {
                    pending.append(Pending(fire: last.end, id: "quote-friday-\(offset)",
                                           title: "Week done! 🙌", body: Quotes.friday(for: day)))
                }
            }

            for (i, o) in occ.enumerated() {
                if o.isLesson && (!o.isFree || a.remindFreePeriods) {
                    // Muted with the bell in Subjects.
                    if o.subject?.alertsOn == false { continue }
                    let details = detailLine(o, a)
                    let leadFire = o.start.addingTimeInterval(-Double(a.leadMinutes) * 60)
                    // If the "X min before" moment has already passed (lesson added at short notice,
                    // or Nudge just launched), fall back to an alert when the lesson starts.
                    let leadPassed = leadFire <= now
                    if a.leadMinutes > 0 && !leadPassed {
                        pending.append(Pending(
                            fire: leadFire,
                            id: "lead-\(o.id)",
                            title: "Next: \(o.title) in \(a.leadMinutes) min",
                            body: "Starts at \(time(o.start))" + (details.isEmpty ? "" : " · " + details)))
                    }
                    if a.leadMinutes == 0 || a.alertAtStart || leadPassed {
                        pending.append(Pending(
                            fire: o.start, id: "start-\(o.id)",
                            title: "\(o.title) starts now",
                            body: details.isEmpty ? "Until \(time(o.end))" : details))
                    }
                } else if o.slot.kind.isBreak && a.beforeBreakEnds {
                    let after = occ.dropFirst(i + 1).first { $0.isLesson && !$0.isFree }
                    let body = after.map { n -> String in
                        let d = detailLine(n, a)
                        return "Next: \(n.title)" + (d.isEmpty ? "" : " · " + d)
                    } ?? "Back at \(time(o.end))"
                    pending.append(Pending(
                        fire: o.end.addingTimeInterval(-Double(a.breakLeadMinutes) * 60),
                        id: "break-\(o.id)",
                        title: "\(o.title) ends in \(a.breakLeadMinutes) min",
                        body: body))
                }
            }
        }

        let sound = a.sound.notificationSound
        return pending
            .filter { $0.fire > now }
            .sorted { $0.fire < $1.fire }
            .prefix(limit)
            .map { p in
                let content = UNMutableNotificationContent()
                content.title = p.title
                content.body = p.body
                content.categoryIdentifier = categoryID
                content.sound = sound
                let parts = cal.dateComponents([.year, .month, .day, .hour, .minute], from: p.fire)
                let trigger = UNCalendarNotificationTrigger(dateMatching: parts, repeats: false)
                return UNNotificationRequest(identifier: idPrefix + p.id, content: content, trigger: trigger)
            }
    }

    /// "Room 12 · Mr Smith · Bring: calculator", honouring the user's toggles.
    static func detailLine(_ o: Occurrence, _ a: TimetableAlerts) -> String {
        var parts: [String] = []
        if a.showRoom, !o.room.isEmpty { parts.append("Room \(o.room)") }
        if a.showTeacher, !o.teacher.isEmpty { parts.append(o.teacher) }
        if a.showNote, !o.note.isEmpty { parts.append("Bring: \(o.note)") }
        return parts.joined(separator: " · ")
    }

    private static func bringList(_ lessons: [Occurrence], _ a: TimetableAlerts) -> String {
        guard a.showNote else { return "" }
        let notes = lessons.map(\.note).filter { !$0.isEmpty }
        return notes.isEmpty ? "" : "\nBring: " + notes.joined(separator: ", ")
    }
}
