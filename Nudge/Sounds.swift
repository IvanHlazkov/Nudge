import AppKit
import AVFoundation
import SwiftUI
import UniformTypeIdentifiers
import UserNotifications

extension AlertSound {
    /// Sounds that ship with Nudge (in the app bundle, under Sounds/).
    static let builtIn: [AlertSound] = [.sunrise, .standard, .chime, .schoolBell, .softPop]

    var title: String {
        switch self {
        case .standard: return "macOS default"
        case .chime: return "Nudge Chime"
        case .schoolBell: return "School Bell"
        case .softPop: return "Soft Pop"
        case .sunrise: return "Sunrise"
        case .custom:
            let t = Prefs.shared.customSoundTitle
            return t.isEmpty ? "Your own sound" : t
        case .silent: return "None"
        }
    }

    /// File name in the app bundle for Nudge's own sounds.
    var bundleFile: String? {
        switch self {
        case .chime: return "NudgeChime.caf"
        case .schoolBell: return "SchoolBell.caf"
        case .softPop: return "SoftPop.caf"
        case .sunrise: return "Sunrise.caf"
        default: return nil
        }
    }

    /// The file this sound plays, if it's a file (used for previews).
    var fileURL: URL? {
        if let bundleFile {
            let name = (bundleFile as NSString).deletingPathExtension
            return Bundle.main.url(forResource: name, withExtension: "caf")
        }
        if self == .custom, let url = CustomSound.currentURL { return url }
        return nil
    }

    /// The sound macOS attaches to the notification. Nudge's own sounds are played by
    /// Nudge itself (see AlertScheduler), because macOS often swaps them for its default sound.
    var notificationSound: UNNotificationSound? {
        switch self {
        case .silent: return nil
        case .standard: return .default
        case .custom where CustomSound.currentURL == nil: return .default
        default: return nil
        }
    }

    /// True when Nudge plays this sound itself at alert time.
    var nudgePlays: Bool {
        self != .silent && notificationSound == nil
    }

    func preview() {
        SoundPreview.play(self)
    }
}

enum SoundPreview {
    private static var current: NSSound?

    static func play(_ sound: AlertSound) {
        current?.stop()
        switch sound {
        case .silent:
            current = nil
        case .standard:
            current = nil
            NSSound.beep()
        default:
            guard let url = sound.fileURL else { NSSound.beep(); return }
            current = NSSound(contentsOf: url, byReference: true)
            current?.play()
        }
    }
}

/// The user's own sound. Notifications can only play sounds from the app bundle or
/// the app's Library/Sounds folder, in CAF/AIFF/WAV and under 30 seconds, so any
/// picked audio file is converted and trimmed into Library/Sounds.
enum CustomSound {
    static let maxSeconds = 29.0
    private static let prefix = "NudgeCustom-"

    static var folder: URL {
        FileManager.default.urls(for: .libraryDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Sounds", isDirectory: true)
    }

    static var currentURL: URL? {
        let file = Prefs.shared.customSoundFile
        guard !file.isEmpty else { return nil }
        let url = folder.appendingPathComponent(file)
        return FileManager.default.fileExists(atPath: url.path) ? url : nil
    }

    enum ImportError: LocalizedError {
        case unreadable
        var errorDescription: String? { "Nudge couldn't read that sound file. Try a WAV, AIFF, MP3 or M4A file." }
    }

    /// Shows an Open panel. Returns true if a sound was imported, and throws if it couldn't be read.
    @discardableResult
    static func choose() throws -> Bool {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.audio]
        panel.allowsMultipleSelection = false
        panel.message = "Pick a sound for Nudge alerts. Longer sounds are cut to 30 seconds."
        panel.level = .modalPanel
        NSApp.activate(ignoringOtherApps: true)
        guard panel.runModal() == .OK, let url = panel.url else { return false }
        let file = try importFile(url)
        let prefs = Prefs.shared
        prefs.customSoundTitle = url.deletingPathExtension().lastPathComponent
        prefs.customSoundFile = file
        return true
    }

    static func importFile(_ source: URL) throws -> String {
        let input: AVAudioFile
        do { input = try AVAudioFile(forReading: source) } catch { throw ImportError.unreadable }

        let format = input.processingFormat
        let maxFrames = AVAudioFramePosition(format.sampleRate * maxSeconds)
        let frames = AVAudioFrameCount(max(0, min(input.length, maxFrames)))
        guard frames > 0,
              let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames) else {
            throw ImportError.unreadable
        }
        try input.read(into: buffer, frameCount: frames)
        if input.length > maxFrames { fadeOut(buffer, seconds: 0.4) }

        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        removeOldFiles()

        // A new name each time, so macOS doesn't keep playing a cached older sound.
        let name = prefix + UUID().uuidString.prefix(8) + ".caf"
        let target = folder.appendingPathComponent(name)
        let settings: [String: Any] = [
            AVFormatIDKey: kAudioFormatLinearPCM,
            AVSampleRateKey: format.sampleRate,
            AVNumberOfChannelsKey: format.channelCount,
            AVLinearPCMBitDepthKey: 16,
            AVLinearPCMIsFloatKey: false,
            AVLinearPCMIsBigEndianKey: false
        ]
        do {
            let output = try AVAudioFile(forWriting: target, settings: settings,
                                         commonFormat: format.commonFormat,
                                         interleaved: format.isInterleaved)
            try output.write(from: buffer)
        }
        return name
    }

    private static func removeOldFiles() {
        let fm = FileManager.default
        let files = (try? fm.contentsOfDirectory(atPath: folder.path)) ?? []
        for f in files where f.hasPrefix(prefix) {
            try? fm.removeItem(at: folder.appendingPathComponent(f))
        }
    }

    private static func fadeOut(_ buffer: AVAudioPCMBuffer, seconds: Double) {
        guard let channels = buffer.floatChannelData else { return }
        let total = Int(buffer.frameLength)
        let n = min(total, Int(buffer.format.sampleRate * seconds))
        for c in 0..<Int(buffer.format.channelCount) {
            for i in 0..<n {
                channels[c][total - 1 - i] *= Float(i) / Float(n)
            }
        }
    }
}

/// Sound menu with a play button and "Choose your own…".
struct SoundPicker: View {
    @Binding var selection: AlertSound
    @EnvironmentObject var prefs: Prefs
    @State private var error: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Sound").font(.system(size: 13, weight: .semibold))
            HStack(spacing: 6) {
                Menu {
                    ForEach(AlertSound.builtIn, id: \.self) { item(for: $0) }
                    if CustomSound.currentURL != nil { item(for: .custom) }
                    item(for: .silent)
                    Divider()
                    Button("Choose your own…") { chooseCustom() }
                } label: {
                    Text(selection.title).lineLimit(1)
                }
                .menuStyle(.button)
                .frame(maxWidth: .infinity, alignment: .leading)

                Button {
                    selection.preview()
                } label: {
                    Image(systemName: "play.fill").font(.system(size: 11, weight: .semibold))
                }
                .buttonStyle(HoverButtonStyle())
                .disabled(selection == .silent)
                .help("Play")
                .accessibilityLabel("Play sound")
            }
            if let error {
                Text(error)
                    .font(.system(size: 11))
                    .foregroundStyle(Theme.accent)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func item(for sound: AlertSound) -> some View {
        Button {
            selection = sound
            sound.preview()
        } label: {
            if sound == selection {
                Label(sound.title, systemImage: "checkmark")
            } else {
                Text(sound.title)
            }
        }
    }

    private func chooseCustom() {
        do {
            if try CustomSound.choose() {
                error = nil
                selection = .custom
                AlertSound.custom.preview()
            }
        } catch {
            self.error = error.localizedDescription
        }
    }
}
