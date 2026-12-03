import AppKit
import IOKit.pwr_mgt
import UserNotifications

/// Things macOS notifications can't do on their own:
/// - play Nudge's own sounds reliably (macOS often falls back to its default sound,
///   for example when older copies of Nudge are on the Mac), so Nudge plays them itself;
/// - keep the Mac awake so alerts aren't held back while it idle-sleeps;
/// - turn the screen on when an alert arrives.
final class AlertScheduler {
    static let shared = AlertScheduler()

    struct Cue {
        let fire: Date
        /// The sound Nudge plays itself, or nil when macOS plays it (or it's silent).
        let sound: AlertSound?
    }

    private var cues: [Cue] = []
    private var extras: [Cue] = []   // test alerts, kept across reschedules
    private var timer: DispatchSourceTimer?
    private var checkTimer: Timer?
    private var awakeID: IOPMAssertionID = 0
    private var holdingAwake = false

    /// Sounds Nudge plays itself. macOS's own default sound is left to macOS.
    static func playsItself(_ sound: AlertSound) -> Bool {
        sound != .standard && sound != .silent
    }

    func start() {
        guard checkTimer == nil else { return }
        let t = Timer(timeInterval: 60, repeats: true) { [weak self] _ in self?.updateKeepAwake() }
        t.tolerance = 5
        RunLoop.main.add(t, forMode: .common)
        checkTimer = t
    }

    /// Replaces the list of upcoming alerts. Call on the main thread.
    func set(_ new: [Cue]) {
        cues = new.sorted { $0.fire < $1.fire }
        armNext()
        updateKeepAwake()
    }

    /// A one-off alert (the test alert) that survives the next reschedule.
    func addExtra(_ cue: Cue) {
        extras.append(cue)
        armNext()
        updateKeepAwake()
    }

    private var all: [Cue] {
        let now = Date()
        extras.removeAll { $0.fire < now.addingTimeInterval(-90) }
        return (cues + extras).sorted { $0.fire < $1.fire }
    }

    private func armNext() {
        timer?.cancel()
        timer = nil
        let now = Date()
        guard let next = all.first(where: { $0.fire > now.addingTimeInterval(-1) }) else { return }
        let t = DispatchSource.makeTimerSource(queue: .main)
        // Wall-clock deadline, so it still fires at the right moment after the Mac wakes.
        t.schedule(wallDeadline: .now() + max(0, next.fire.timeIntervalSinceNow), leeway: .milliseconds(200))
        t.setEventHandler { [weak self] in self?.fire() }
        t.resume()
        timer = t
    }

    private func fire() {
        let now = Date()
        // Everything due in the last 90 seconds (several alerts can share one minute).
        let due = all.filter { $0.fire <= now.addingTimeInterval(1) && $0.fire > now.addingTimeInterval(-90) }
        cues.removeAll { $0.fire <= now.addingTimeInterval(1) }
        extras.removeAll { $0.fire <= now.addingTimeInterval(1) }

        if !due.isEmpty {
            wakeDisplay()
            if let sound = due.compactMap(\.sound).first { playIfAllowed(sound) }
        }
        armNext()
        updateKeepAwake()
    }

    private func playIfAllowed(_ sound: AlertSound) {
        // Respect "Play sound for notifications" being off for Nudge in System Settings.
        UNUserNotificationCenter.current().getNotificationSettings { settings in
            guard settings.authorizationStatus == .authorized || settings.authorizationStatus == .provisional,
                  settings.soundSetting != .disabled else { return }
            DispatchQueue.main.async {
                // Give the banner a moment so the sound lands with it.
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { sound.preview() }
            }
        }
    }

    // MARK: Power

    private func wakeDisplay() {
        var id: IOPMAssertionID = 0
        let result = IOPMAssertionDeclareUserActivity("Nudge alert" as CFString, kIOPMUserActiveLocal, &id)
        if result == kIOReturnSuccess {
            // The display stays on for the user's normal display-sleep time.
            DispatchQueue.main.asyncAfter(deadline: .now() + 5) { IOPMAssertionRelease(id) }
        }
    }

    /// While an alert is due within the next hour, stop the Mac idle-sleeping so it arrives on time.
    func updateKeepAwake() {
        let now = Date()
        let soon = all.contains { $0.fire > now && $0.fire.timeIntervalSince(now) <= 3600 }

        if soon && !holdingAwake {
            holdingAwake = IOPMAssertionCreateWithName(kIOPMAssertionTypePreventUserIdleSystemSleep as CFString,
                                                       IOPMAssertionLevel(kIOPMAssertionLevelOn),
                                                       "Nudge has an alert coming up" as CFString,
                                                       &awakeID) == kIOReturnSuccess
        } else if !soon && holdingAwake {
            IOPMAssertionRelease(awakeID)
            holdingAwake = false
        }
    }
}
