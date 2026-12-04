import AppKit
import EventKit

/// Puts timetable lessons (and, if wanted, planned reminders) into a "Nudge" calendar
/// in the Calendar app, for the next few weeks. Nudge owns that calendar: events it made
/// are found again by their nudge:// URL and updated or removed when things change.
final class CalendarSync: ObservableObject {
    static let shared = CalendarSync()

    weak var timetable: TimetableStore?
    weak var store: ReminderStore?

    @Published private(set) var lastSynced: Date?
    @Published private(set) var lastError: String?

    private let eventStore = EKEventStore()
    private let prefs = Prefs.shared
    private var pending: DispatchWorkItem?
    private static let calendarTitle = "Nudge"

    var hasAccess: Bool { EKEventStore.authorizationStatus(for: .event) == .fullAccess }

    var accessDenied: Bool {
        let s = EKEventStore.authorizationStatus(for: .event)
        return s == .denied || s == .restricted
    }

    func requestAccess(_ completion: @escaping (Bool) -> Void) {
        if hasAccess { completion(true); return }
        eventStore.requestFullAccessToEvents { [weak self] granted, error in
            if let error { NSLog("Nudge: Calendar access error: \(error.localizedDescription)") }
            DispatchQueue.main.async {
                if granted { self?.eventStore.refreshSourcesIfNecessary() }
                completion(granted)
            }
        }
    }

    func openPrivacySettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Calendars") {
            NSWorkspace.shared.open(url)
        }
    }

    /// Syncs a moment later, so a burst of edits becomes one sync.
    func schedule() {
        pending?.cancel()
        let work = DispatchWorkItem { [weak self] in self?.sync() }
        pending = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5, execute: work)
    }

    // MARK: Sync

    private struct Wanted {
        let title: String
        let start: Date
        let end: Date
        let location: String?
        let notes: String?
    }

    func sync() {
        guard hasAccess else {
            // First run: ask for Calendar access by itself, then sync.
            if prefs.calendarSync, EKEventStore.authorizationStatus(for: .event) == .notDetermined {
                requestAccess { [weak self] granted in if granted { self?.sync() } }
            } else if prefs.calendarSync, accessDenied {
                lastError = "Calendar access is off for Nudge in System Settings › Privacy & Security › Calendars."
            }
            return
        }
        let cal = Calendar.current
        let from = cal.startOfDay(for: Date())
        guard let to = cal.date(byAdding: .day, value: 7 * max(1, prefs.calendarWeeks), to: from) else { return }

        guard prefs.calendarSync else {
            // Turned off: clear what Nudge put in, from today on.
            if let calendar = existingCalendar() { removeEvents(in: calendar, from: from, to: to, keeping: []) }
            return
        }
        guard let calendar = nudgeCalendar() else {
            lastError = "Couldn't create the Nudge calendar."
            return
        }

        let wanted = wantedEvents(from: from, to: to)
        let existing = eventStore.events(matching: eventStore.predicateForEvents(withStart: from, end: to, calendars: [calendar]))
        var byKey: [String: EKEvent] = [:]
        for e in existing {
            guard let key = e.url?.absoluteString, key.hasPrefix("nudge://") else { continue }
            if byKey[key] == nil { byKey[key] = e } else { try? eventStore.remove(e, span: .thisEvent, commit: false) }
        }

        do {
            for (key, w) in wanted {
                let event = byKey.removeValue(forKey: key) ?? EKEvent(eventStore: eventStore)
                if event.calendar == nil { event.calendar = calendar }
                if event.title == w.title, event.startDate == w.start, event.endDate == w.end,
                   (event.location ?? "") == (w.location ?? ""), (event.notes ?? "") == (w.notes ?? "") {
                    continue
                }
                event.title = w.title
                event.startDate = w.start
                event.endDate = w.end
                event.location = w.location
                event.notes = w.notes
                event.url = URL(string: key)
                // Nudge already alerts you; no second Calendar alert.
                event.alarms = nil
                try eventStore.save(event, span: .thisEvent, commit: false)
            }
            for leftover in byKey.values {
                try eventStore.remove(leftover, span: .thisEvent, commit: false)
            }
            try eventStore.commit()
            lastSynced = Date()
            lastError = nil
        } catch {
            eventStore.reset()
            lastError = error.localizedDescription
            NSLog("Nudge: Calendar sync failed: \(error.localizedDescription)")
        }
    }

    private func wantedEvents(from: Date, to: Date) -> [String: Wanted] {
        let cal = Calendar.current
        var out: [String: Wanted] = [:]
        let dayFormat = DateFormatter()
        dayFormat.dateFormat = "yyyyMMdd"

        if prefs.calendarLessons, let config = timetable?.config, config.enabled {
            let engine = TimetableEngine(config: config)
            var day = from
            while day < to {
                for o in engine.occurrences(on: day) {
                    let include = (o.isLesson && !o.isFree) || (prefs.calendarBreaks && o.slot.kind.isBreak)
                    guard include else { continue }
                    var notes: [String] = []
                    if !o.teacher.isEmpty { notes.append(o.teacher) }
                    if !o.note.isEmpty { notes.append("Bring: \(o.note)") }
                    if config.studyOnline, let url = o.joinURL { notes.append("Join: \(url.absoluteString)") }
                    let key = "nudge://lesson/\(dayFormat.string(from: day))/\(o.slot.id.uuidString)"
                    out[key] = Wanted(title: o.title, start: o.start, end: o.end,
                                      location: o.room.isEmpty ? nil : "Room \(o.room)",
                                      notes: notes.isEmpty ? nil : notes.joined(separator: "\n"))
                }
                guard let next = cal.date(byAdding: .day, value: 1, to: day) else { break }
                day = next
            }
        }

        if prefs.calendarReminders, let store {
            for r in store.items where r.kind == .planned && !r.done {
                guard let due = r.due, due >= from, due < to else { continue }
                out["nudge://reminder/\(r.id.uuidString)"] = Wanted(
                    title: r.title, start: due, end: due.addingTimeInterval(15 * 60),
                    location: nil, notes: "Reminder from Nudge")
            }
        }
        return out
    }

    private func removeEvents(in calendar: EKCalendar, from: Date, to: Date, keeping: Set<String>) {
        let events = eventStore.events(matching: eventStore.predicateForEvents(withStart: from, end: to, calendars: [calendar]))
        var changed = false
        for e in events {
            guard let key = e.url?.absoluteString, key.hasPrefix("nudge://"), !keeping.contains(key) else { continue }
            try? eventStore.remove(e, span: .thisEvent, commit: false)
            changed = true
        }
        if changed { try? eventStore.commit() }
    }

    // MARK: The Nudge calendar

    private func existingCalendar() -> EKCalendar? {
        if !prefs.calendarID.isEmpty, let c = eventStore.calendar(withIdentifier: prefs.calendarID) { return c }
        return eventStore.calendars(for: .event).first { $0.title == Self.calendarTitle && $0.allowsContentModifications }
    }

    private func nudgeCalendar() -> EKCalendar? {
        if let c = existingCalendar() {
            if prefs.calendarID != c.calendarIdentifier { prefs.calendarID = c.calendarIdentifier }
            return c
        }
        let calendar = EKCalendar(for: .event, eventStore: eventStore)
        calendar.title = Self.calendarTitle
        calendar.cgColor = NSColor(red: 1.0, green: 0.608, blue: 0.361, alpha: 1).cgColor
        // Same account as your default calendar (usually iCloud, so it reaches your iPhone too).
        let sources = [eventStore.defaultCalendarForNewEvents?.source,
                       eventStore.sources.first { $0.sourceType == .calDAV },
                       eventStore.sources.first { $0.sourceType == .local }].compactMap { $0 }
        for source in sources {
            calendar.source = source
            do {
                try eventStore.saveCalendar(calendar, commit: true)
                prefs.calendarID = calendar.calendarIdentifier
                return calendar
            } catch {
                NSLog("Nudge: couldn't create calendar in \(source.title): \(error.localizedDescription)")
            }
        }
        return nil
    }
}
