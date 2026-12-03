import AppKit
import Combine
import UniformTypeIdentifiers

final class TimetableStore: ObservableObject {
    @Published var config: TimetableConfig

    /// Called (debounced) after the timetable changes and has been saved.
    var onChange: (() -> Void)?

    private let fileURL: URL
    private var bag = Set<AnyCancellable>()

    var engine: TimetableEngine { TimetableEngine(config: config) }

    init() {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        let dir = base.appendingPathComponent("Nudge", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        fileURL = dir.appendingPathComponent("timetable.json")

        config = Self.read(fileURL) ?? .makeDefault()
        syncDays()

        $config
            .dropFirst()
            .debounce(for: .milliseconds(400), scheduler: RunLoop.main)
            .sink { [weak self] _ in
                guard let self else { return }
                self.syncDays()
                self.persist()
                self.onChange?()
            }
            .store(in: &bag)
    }

    /// Make sure every cycle day the current setup needs exists. Days are never deleted,
    /// so switching cycle type back and forth doesn't lose lessons.
    func syncDays() {
        let existing = Set(config.days.map(\.key))
        let missing = engine.expectedKeys().filter { !existing.contains($0) }
        guard !missing.isEmpty else { return }
        let defaultSchedule = config.bellSchedules.first?.id
        config.days += missing.map { CycleDay(key: $0, bellScheduleID: defaultSchedule) }
    }

    func dayIndex(for key: String) -> Int? {
        config.days.firstIndex { $0.key == key }
    }

    func reset() {
        let enabled = config.enabled
        config = .makeDefault()
        config.enabled = enabled
        syncDays()
    }

    // MARK: Import / export

    func exportJSON() {
        guard let data = encode(config) else { return }
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.json]
        panel.nameFieldStringValue = "Nudge Timetable.json"
        panel.level = .modalPanel
        NSApp.activate(ignoringOtherApps: true)
        if panel.runModal() == .OK, let url = panel.url {
            try? data.write(to: url, options: .atomic)
        }
    }

    /// Returns an error message, or nil on success / cancel.
    @discardableResult
    func importJSON() -> String? {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.json]
        panel.allowsMultipleSelection = false
        panel.level = .modalPanel
        NSApp.activate(ignoringOtherApps: true)
        guard panel.runModal() == .OK, let url = panel.url else { return nil }
        guard let imported = Self.read(url) else { return "That file isn't a Nudge timetable." }
        config = imported
        syncDays()
        return nil
    }

    // MARK: Persistence

    private func persist() {
        if let data = encode(config) {
            try? data.write(to: fileURL, options: .atomic)
        }
    }

    private func encode(_ config: TimetableConfig) -> Data? {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try? encoder.encode(config)
    }

    private static func read(_ url: URL) -> TimetableConfig? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try? decoder.decode(TimetableConfig.self, from: data)
    }
}
