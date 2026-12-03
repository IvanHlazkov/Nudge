import AppKit
import SwiftUI

final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    static private(set) var shared: AppDelegate!

    let store = ReminderStore()
    let timetable = TimetableStore()
    let notes = NoteStore()
    let prefs = Prefs.shared
    private var panel: FloatingPanel!
    private var hotKey: HotKey?
    private var clickAway: ClickAwayWatcher?
    private var minuteTimer: Timer?
    private var keyMonitor: Any?

    private let desktopLevel = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopIconWindow)) + 1)

    override init() {
        super.init()
        AppDelegate.shared = self
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        if prefs.openAtLogin { LoginItem.set(true) }

        let notifications = NotificationManager.shared
        notifications.store = store
        notifications.timetable = timetable
        notifications.onOpen = { [weak self] in
            guard let self else { return }
            Task { @MainActor in self.showPanel(focus: false) }
        }
        notifications.setUp()

        RemindersExporter.shared.store = store
        RemindersExporter.shared.startWatching()

        AlertScheduler.shared.start()
        CalendarSync.shared.timetable = timetable
        CalendarSync.shared.store = store

        store.onChange = { [weak self] change in self?.handle(change) }
        prefs.onChange = { [weak self] key in self?.prefChanged(key) }
        // One-time switch to the new Sunrise sound for reminders and the timetable.
        if !UserDefaults.standard.bool(forKey: "didSwitchToSunrise") {
            UserDefaults.standard.set(true, forKey: "didSwitchToSunrise")
            prefs.sound = .sunrise
            timetable.config.alerts.sound = .sunrise
        }
        timetable.onChange = {
            NotificationManager.shared.reschedule()
            CalendarSync.shared.schedule()
        }

        buildPanel()

        hotKey = HotKey { [weak self] in
            guard let self else { return }
            Task { @MainActor in self.toggle() }
        }

        clickAway = ClickAwayWatcher { [weak self] in
            guard let self else { return }
            Task { @MainActor in self.clickedAway() }
        }
        clickAway?.start()

        notifications.reschedule()
        CalendarSync.shared.schedule()
        startMinuteTimer()
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self, event.window === self.panel else { return event }
            let mods = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
            if mods == .control, event.charactersIgnoringModifiers?.lowercased() == "n" {
                UIState.shared.toggleNoteMode()
                return nil
            }
            return event
        }
        UpdateChecker.shared.start()

        NotificationCenter.default.addObserver(forName: .NSCalendarDayChanged, object: nil, queue: .main) { [weak self] _ in
            guard let self else { return }
            Task { @MainActor in self.dayChanged() }
        }
        NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { [weak self] _ in
            guard let self else { return }
            Task { @MainActor in self.dayChanged() }
        }
    }

    private func startMinuteTimer() {
        let start = Calendar.current.nextDate(after: Date(), matching: DateComponents(second: 0),
                                              matchingPolicy: .nextTime) ?? Date().addingTimeInterval(60)
        let timer = Timer(fire: start, interval: 60, repeats: true) { [weak self] _ in
            self?.store.tick()
        }
        timer.tolerance = 2
        RunLoop.main.add(timer, forMode: .common)
        minuteTimer = timer
    }

    private func buildPanel() {
        let root = RootView()
            .environmentObject(store)
            .environmentObject(notes)
            .environmentObject(prefs)
            .environmentObject(timetable)
            .environmentObject(UIState.shared)
        let hosting = NSHostingView(rootView: root)
        hosting.frame = NSRect(x: 0, y: 0, width: RootView.size.width, height: RootView.size.height)

        panel = FloatingPanel(contentRect: hosting.frame)
        panel.contentView = hosting
        panel.delegate = self
        if !panel.setFrameUsingName(FloatingPanel.autosaveName) { panel.center() }
        panel.setFrameAutosaveName(FloatingPanel.autosaveName)
        applyLevel()
        panel.orderFrontRegardless()
        Task { @MainActor in self.panel.invalidateShadow() }
    }

    private func applyLevel() {
        if panel.isKeyWindow || prefs.position == .onTop {
            panel.level = .floating
        } else {
            panel.level = desktopLevel
        }
    }

    func showPanel(focus: Bool) {
        RemindersExporter.shared.schedulePull()
        panel.level = .floating
        panel.orderFrontRegardless()
        panel.makeKey()
        if focus {
            UIState.shared.showSettings = false
            UIState.shared.showTimetableEditor = false
            UIState.shared.noteMode = false
            UIState.shared.focusToken += 1
        }
    }

    func hidePanel() {
        panel.makeFirstResponder(nil)
        panel.orderOut(nil)
    }

    private func clickedAway() {
        guard prefs.hideOnClickAway, panel.isVisible else { return }
        hidePanel()
    }

    func showSettings() {
        UIState.shared.showTimetableEditor = false
        UIState.shared.showSettings = true
        showPanel(focus: false)
    }

    private func toggle() {
        if panel.isVisible && panel.isKeyWindow {
            hidePanel()
        } else {
            showPanel(focus: true)
        }
    }

    func windowDidBecomeKey(_ notification: Notification) {
        panel.level = .floating
    }

    func windowDidResignKey(_ notification: Notification) {
        applyLevel()
    }

    private func handle(_ change: ReminderStore.Change) {
        NotificationManager.shared.reschedule()
        if prefs.calendarReminders { CalendarSync.shared.schedule() }
        guard !store.syncing else { return }
        let exporter = RemindersExporter.shared
        switch change {
        case .added(let r), .updated(let r): exporter.export(r)
        case .removed(let r): exporter.remove(r)
        }
    }

    private func prefChanged(_ key: String) {
        switch key {
        case "position": applyLevel()
        case "sound", "morningSummary", "use24h", "customSoundFile":
            NotificationManager.shared.reschedule()
        case "remindersListID": RemindersExporter.shared.exportAll()
        case "calendarSyncOn", "calendarWeeks", "calendarLessons", "calendarBreaks", "calendarReminders":
            CalendarSync.shared.schedule()
        default: break
        }
    }

    private func dayChanged() {
        store.tick()
        RemindersExporter.shared.schedulePull()
        NotificationManager.shared.reschedule()
        CalendarSync.shared.schedule()
    }
}
