import Foundation
import AppKit
import UserNotifications

final class NotificationManager: NSObject, UNUserNotificationCenterDelegate {
    static let shared = NotificationManager()

    weak var store: ReminderStore?
    weak var timetable: TimetableStore?
    var onOpen: (() -> Void)?

    private let center = UNUserNotificationCenter.current()
    private let prefs = Prefs.shared
    private let categoryID = "NUDGE_REMINDER"
    let lessonCategoryID = "NUDGE_LESSON"
    /// macOS keeps at most 64 pending notifications per app.
    private let pendingLimit = 60
    private let timetableBudget = 26
    private let snoozePrefix = "snooze-"
    private let testPrefix = "test-"

    func setUp() {
        center.delegate = self
        updateCategories()
        center.requestAuthorization(options: [.alert, .sound, .badge]) { _, error in
            if let error { NSLog("Nudge: notification permission error: \(error.localizedDescription)") }
        }
    }

    private func updateCategories() {
        let done = UNNotificationAction(identifier: "DONE", title: "Mark done", options: [])
        let tenMinutes = UNNotificationAction(identifier: "SNOOZE_10", title: "Snooze 10 min", options: [])
        let oneHour = UNNotificationAction(identifier: "SNOOZE_60", title: "Snooze 1 hour", options: [])
        let tomorrow = UNNotificationAction(identifier: "SNOOZE_TOMORROW", title: "Tomorrow", options: [])
        let category = UNNotificationCategory(identifier: categoryID,
                                              actions: [done, tenMinutes, oneHour, tomorrow],
                                              intentIdentifiers: [], options: [])
        let lesson = UNNotificationCategory(identifier: lessonCategoryID, actions: [],
                                            intentIdentifiers: [], options: [])
        center.setNotificationCategories([category, lesson])
    }

    private func snoozeDate(for action: String, due: Date?) -> Date? {
        let now = Date()
        let cal = Calendar.current
        switch action {
        case "SNOOZE_10":
            return now.addingTimeInterval(10 * 60)
        case "SNOOZE_60":
            return now.addingTimeInterval(60 * 60)
        case "SNOOZE_TOMORROW":
            guard let tomorrow = cal.date(byAdding: .day, value: 1, to: cal.startOfDay(for: now)) else { return nil }
            let hour = due.map { cal.component(.hour, from: $0) } ?? 9
            let minute = due.map { cal.component(.minute, from: $0) } ?? 0
            return cal.date(bySettingHour: hour, minute: minute, second: 0, of: tomorrow)
        default:
            return nil
        }
    }

    func reschedule() {
        guard let store else { return }
        updateCategories()

        let items = store.items
        let reminderSound = prefs.sound.notificationSound
        let summaryOn = prefs.morningSummary
        let use24h = prefs.use24h
        let categoryID = self.categoryID
        let snoozePrefix = self.snoozePrefix
        let testPrefix = self.testPrefix
        let lessonRequests = timetable.map { TimetableAlertBuilder.requests(config: $0.config,
                                                                          use24h: use24h,
                                                                          categoryID: lessonCategoryID,
                                                                          limit: timetableBudget) } ?? []
        let reminderBudget = pendingLimit - lessonRequests.count
        let reminderPlays = prefs.sound.nudgePlays ? prefs.sound : nil
        let lessonSound = timetable?.config.alerts.sound
        let lessonPlays = (lessonSound?.nudgePlays ?? false) ? lessonSound : nil

        center.getPendingNotificationRequests { [weak self] requests in
            guard let self else { return }
            let old = requests.map(\.identifier).filter { !$0.hasPrefix(snoozePrefix) && !$0.hasPrefix(testPrefix) }
            self.center.removePendingNotificationRequests(withIdentifiers: old)

            let now = Date()
            let cal = Calendar.current

            let upcoming = items
                .filter { $0.kind == .planned && !$0.done && ($0.due ?? .distantPast) > now }
                .sorted { ($0.due ?? now) < ($1.due ?? now) }
                .prefix(reminderBudget)

            for r in upcoming {
                guard let due = r.due else { continue }
                let content = UNMutableNotificationContent()
                content.title = r.title
                content.body = "Due at \(Fmt.time(due, use24h: use24h))"
                content.categoryIdentifier = categoryID
                content.userInfo = ["id": r.id.uuidString]
                content.sound = reminderSound
                let parts = cal.dateComponents([.year, .month, .day, .hour, .minute], from: due)
                let trigger = UNCalendarNotificationTrigger(dateMatching: parts, repeats: false)
                self.center.add(UNNotificationRequest(identifier: r.id.uuidString, content: content, trigger: trigger))
            }

            for request in lessonRequests { self.center.add(request) }

            // Cues for Nudge's own sound, screen wake and keep-awake.
            var cues = upcoming.compactMap { r in r.due.map { AlertScheduler.Cue(fire: $0, sound: reminderPlays) } }
            cues += lessonRequests.compactMap { req in
                (req.trigger as? UNCalendarNotificationTrigger)?.nextTriggerDate()
                    .map { AlertScheduler.Cue(fire: $0, sound: lessonPlays) }
            }
            let publish = { (list: [AlertScheduler.Cue]) in
                DispatchQueue.main.async { AlertScheduler.shared.set(list) }
            }

            guard summaryOn else { publish(cues); return }
            guard var next = cal.date(bySettingHour: 9, minute: 0, second: 0, of: now) else { publish(cues); return }
            if next <= now, let tomorrow = cal.date(byAdding: .day, value: 1, to: next) { next = tomorrow }
            let general = items.filter { $0.kind == .general && !$0.done }
            guard !general.isEmpty else { publish(cues); return }
            cues.append(AlertScheduler.Cue(fire: next, sound: reminderPlays))
            publish(cues)

            let content = UNMutableNotificationContent()
            content.title = "Good morning · \(general.count) reminder\(general.count == 1 ? "" : "s") to do"
            content.body = general.prefix(4).map(\.title).joined(separator: ", ")
            content.sound = reminderSound
            let parts = cal.dateComponents([.year, .month, .day, .hour, .minute], from: next)
            let trigger = UNCalendarNotificationTrigger(dateMatching: parts, repeats: false)
            self.center.add(UNNotificationRequest(identifier: "summary", content: content, trigger: trigger))
        }
    }

    // MARK: Permission status and test alert

    enum Permission {
        case allowed, denied, notAsked, quiet
    }

    /// Reports whether macOS lets Nudge show alerts. Asks for permission if it hasn't been asked yet.
    func checkPermission(_ done: @escaping (Permission) -> Void) {
        center.getNotificationSettings { [weak self] settings in
            let report: (Permission) -> Void = { p in DispatchQueue.main.async { done(p) } }
            switch settings.authorizationStatus {
            case .notDetermined:
                self?.center.requestAuthorization(options: [.alert, .sound, .badge]) { granted, error in
                    if let error { NSLog("Nudge: notification permission error: \(error.localizedDescription)") }
                    report(granted ? .allowed : .denied)
                }
            case .denied:
                report(.denied)
            default:
                // Allowed, but banners switched off in System Settings.
                report(settings.alertSetting == .enabled ? .allowed : .quiet)
            }
        }
    }

    /// Sends a sample alert in 5 seconds.
    func sendTest(title: String, body: String, sound: AlertSound) {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.categoryIdentifier = lessonCategoryID
        content.sound = sound.notificationSound
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 5, repeats: false)
        AlertScheduler.shared.addExtra(.init(fire: Date().addingTimeInterval(5),
                                             sound: sound.nudgePlays ? sound : nil))
        center.add(UNNotificationRequest(identifier: testPrefix + UUID().uuidString,
                                         content: content, trigger: trigger)) { error in
            if let error { NSLog("Nudge: test alert failed: \(error.localizedDescription)") }
        }
    }

    func openSystemSettings() {
        let id = Bundle.main.bundleIdentifier ?? ""
        let urls = ["x-apple.systempreferences:com.apple.Notifications-Settings.extension?id=\(id)",
                    "x-apple.systempreferences:com.apple.preference.notifications"]
        for s in urls {
            if let url = URL(string: s), NSWorkspace.shared.open(url) { return }
        }
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                willPresent notification: UNNotification,
                                withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler([.banner, .list, .sound])
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                didReceive response: UNNotificationResponse,
                                withCompletionHandler completionHandler: @escaping () -> Void) {
        let request = response.notification.request
        let idString = request.content.userInfo["id"] as? String
        let id = idString.flatMap(UUID.init(uuidString:))

        if request.content.categoryIdentifier == lessonCategoryID {
            DispatchQueue.main.async { UIState.shared.mode = .timetable }
        }

        switch response.actionIdentifier {
        case "DONE":
            if let id {
                DispatchQueue.main.async { [weak self] in self?.store?.setDone(id, true) }
            }
        case "SNOOZE_10", "SNOOZE_60", "SNOOZE_TOMORROW":
            let action = response.actionIdentifier
            if let id {
                DispatchQueue.main.async { [weak self] in
                    guard let self, let store = self.store else { return }
                    let due = store.reminder(id)?.due
                    if let date = self.snoozeDate(for: action, due: due) {
                        store.snooze(id, until: date)
                    }
                }
            }
        default:
            onOpen?()
        }
        completionHandler()
    }
}
