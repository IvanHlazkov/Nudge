import SwiftUI

// MARK: - Shared helpers

extension Color {
    init(hex: String) {
        var s = hex.trimmingCharacters(in: .whitespaces)
        if s.hasPrefix("#") { s.removeFirst() }
        let v = UInt64(s, radix: 16) ?? 0x9682FF
        self.init(red: Double((v >> 16) & 0xFF) / 255,
                  green: Double((v >> 8) & 0xFF) / 255,
                  blue: Double(v & 0xFF) / 255)
    }
}

enum SubjectPalette {
    static let colors = ["#FF9B5C", "#9682FF", "#4AA8FF", "#6FE0A0", "#FF6B8A",
                         "#FFD15C", "#5CD6D6", "#C77DFF", "#B0B0B0", "#FF7A45"]
}

extension Fmt {
    static func range(_ a: Date, _ b: Date, use24h: Bool) -> String {
        time(a, use24h: use24h) + "–" + time(b, use24h: use24h)
    }

    /// "in 8 min", "in 1 h 20 min", or "Mon 8:50" when it isn't today.
    static func countdown(to date: Date, from now: Date, use24h: Bool) -> String {
        guard Calendar.current.isDate(date, inSameDayAs: now) else {
            return dayLabel(date) + ", " + time(date, use24h: use24h)
        }
        let mins = max(0, Int((date.timeIntervalSince(now) / 60).rounded(.up)))
        if mins < 60 { return "in \(mins) min" }
        let h = mins / 60, m = mins % 60
        return m == 0 ? "in \(h) h" : "in \(h) h \(m) min"
    }
}

// MARK: - Timetable mode

struct TimetableView: View {
    @EnvironmentObject var tt: TimetableStore
    @EnvironmentObject var ui: UIState

    var body: some View {
        if tt.config.enabled {
            TimelineView(.periodic(from: .now, by: 20)) { context in
                HStack(spacing: 14) {
                    NowNextCard(now: context.date)
                    DayCard(now: context.date)
                }
            }
        } else {
            setupPrompt
        }
    }

    private var setupPrompt: some View {
        VStack(spacing: 12) {
            Image(systemName: "calendar.badge.clock")
                .font(.system(size: 34))
                .foregroundStyle(Theme.accent)
            Text("Set up your timetable")
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(.white)
            Text("Add your periods, breaks and lessons.\nNudge will remind you before each lesson.")
                .font(.system(size: 13))
                .foregroundStyle(Theme.secondary)
                .multilineTextAlignment(.center)
            Button {
                ui.showTimetableEditor = true
            } label: {
                Label("Set up timetable", systemImage: "pencil")
                    .font(.system(size: 13, weight: .semibold))
            }
            .buttonStyle(HoverButtonStyle(active: true))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Theme.card))
    }
}

private struct NowNextCard: View {
    let now: Date
    @EnvironmentObject var tt: TimetableStore
    @EnvironmentObject var prefs: Prefs
    @EnvironmentObject var ui: UIState

    var body: some View {
        let engine = tt.engine
        let current = engine.current(at: now)
        let next = engine.nextLesson(after: now)

        VStack(alignment: .leading, spacing: 0) {
            HStack {
                sectionLabel("Now")
                Spacer()
                Button {
                    ui.showTimetableEditor = true
                } label: {
                    Image(systemName: "pencil").font(.system(size: 13, weight: .semibold))
                }
                .buttonStyle(HoverButtonStyle())
                .help("Edit timetable")
                .accessibilityLabel("Edit timetable")
            }

            if let current {
                currentBlock(current)
            } else {
                Text(engine.isSchoolDay(now) ? "No lesson right now" : "No school today")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(Theme.secondary)
                    .padding(.top, 6)
            }

            Rectangle().fill(Color.white.opacity(0.08)).frame(height: 1).padding(.vertical, 14)

            sectionLabel("Next lesson")
            if let next {
                nextBlock(next)
            } else {
                Text("Nothing in the next two weeks")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(Theme.secondary)
                    .padding(.top, 6)
            }
            Spacer(minLength: 0)
        }
        .padding(14)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Theme.card))
    }

    private func sectionLabel(_ text: String) -> some View {
        Text(text.uppercased())
            .font(.system(size: 11, weight: .bold))
            .tracking(0.6)
            .foregroundStyle(Theme.secondary)
    }

    private func currentBlock(_ o: Occurrence) -> some View {
        let total = o.end.timeIntervalSince(o.start)
        let done = now.timeIntervalSince(o.start)
        let left = max(0, Int((o.end.timeIntervalSince(now) / 60).rounded(.up)))
        let color = o.colorHex.map(Color.init(hex:)) ?? Color(white: 0.6)
        return VStack(alignment: .leading, spacing: 8) {
            subjectTitle(o, size: 18)
            Text("Until \(Fmt.time(o.end, use24h: prefs.use24h)) · \(left) min left")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(Theme.secondary)
            ProgressView(value: min(1, max(0, done / max(total, 1))))
                .tint(color)
                .controlSize(.small)
            details(o)
            joinButton(o)
        }
        .padding(.top, 6)
    }

    private func nextBlock(_ o: Occurrence) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                subjectTitle(o, size: 22)
                Spacer()
                Text(Fmt.countdown(to: o.start, from: now, use24h: prefs.use24h))
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(Theme.dateText)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Capsule().fill(Theme.dateBackground))
            }
            Text("\(Fmt.range(o.start, o.end, use24h: prefs.use24h)) · \(o.slot.name)")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(Theme.secondary)
            details(o)
            // The Join button appears 10 minutes before an online lesson starts.
            if o.start.timeIntervalSince(now) <= 10 * 60 { joinButton(o) }
        }
        .padding(.top, 6)
    }

    private func subjectTitle(_ o: Occurrence, size: CGFloat) -> some View {
        HStack(spacing: 8) {
            Circle()
                .fill(o.colorHex.map(Color.init(hex:)) ?? Color(white: 0.5))
                .frame(width: 10, height: 10)
            Text(o.title)
                .font(.system(size: size, weight: .bold))
                .foregroundStyle(.white)
                .lineLimit(1)
        }
    }

    @ViewBuilder
    private func joinButton(_ o: Occurrence) -> some View {
        if tt.config.studyOnline, o.isLesson, let url = o.joinURL {
            Button {
                NSWorkspace.shared.open(url)
            } label: {
                Label("Join \(o.title)", systemImage: "video.fill")
                    .font(.system(size: 13, weight: .semibold))
                    .lineLimit(1)
            }
            .buttonStyle(HoverButtonStyle(active: true))
            .help(url.absoluteString)
            .padding(.top, 2)
        }
    }

    @ViewBuilder
    private func details(_ o: Occurrence) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            if !o.room.isEmpty { detail("mappin.and.ellipse", "Room \(o.room)") }
            if !o.teacher.isEmpty { detail("person", o.teacher) }
            if !o.note.isEmpty { detail("backpack", o.note) }
        }
    }

    private func detail(_ icon: String, _ text: String) -> some View {
        HStack(spacing: 6) {
            Image(systemName: icon).frame(width: 16)
            Text(text).lineLimit(1)
        }
        .font(.system(size: 12, weight: .medium))
        .foregroundStyle(Color(white: 0.88))
    }
}

private struct DayCard: View {
    let now: Date
    @EnvironmentObject var tt: TimetableStore
    @EnvironmentObject var prefs: Prefs
    @EnvironmentObject var ui: UIState

    private var cal: Calendar { Calendar.current }

    private func day(_ offset: Int) -> Date {
        cal.date(byAdding: .day, value: offset, to: cal.startOfDay(for: now)) ?? now
    }

    var body: some View {
        let engine = tt.engine
        let date = day(ui.timetableDayOffset)
        let items = engine.occurrences(on: date)

        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(Fmt.dayLabel(date))
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(.white)
                Text(subtitle(engine, date))
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.secondary)
                    .lineLimit(1)
                Spacer()
                if ui.timetableDayOffset != 0 {
                    Button("Today") { ui.timetableDayOffset = 0 }
                        .buttonStyle(HoverButtonStyle())
                        .font(.system(size: 12, weight: .semibold))
                }
            }

            Group {
                if items.isEmpty {
                    Text(engine.isHoliday(date) ? "Holiday · no lessons" : "No school")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(Color(white: 0.77))
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    ScrollView {
                        VStack(spacing: 2) {
                            ForEach(items) { row($0) }
                        }
                    }
                    .scrollIndicators(.never)
                }
            }
            .frame(maxHeight: .infinity)
            .padding(.top, 8)

            footer
        }
        .padding(.horizontal, 14)
        .padding(.top, 14)
        .padding(.bottom, 6)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Theme.card))
    }

    private func subtitle(_ engine: TimetableEngine, _ date: Date) -> String {
        guard let key = engine.dayKey(for: date) else { return "" }
        let lessons = engine.occurrences(on: date).filter { $0.isLesson && !$0.isFree }.count
        return engine.label(for: key) + " · \(lessons) lesson\(lessons == 1 ? "" : "s")"
    }

    private func row(_ o: Occurrence) -> some View {
        let isNow = o.start <= now && now < o.end
        let dim = !o.isLesson || o.isFree
        return HStack(spacing: 10) {
            Text(Fmt.range(o.start, o.end, use24h: prefs.use24h))
                .font(.system(size: 12, weight: .semibold).monospacedDigit())
                .foregroundStyle(dim ? Theme.secondary : Theme.dateText)
                .frame(width: prefs.use24h ? 92 : 124, alignment: .leading)
            RoundedRectangle(cornerRadius: 2)
                .fill(o.colorHex.map(Color.init(hex:)) ?? Color.white.opacity(0.15))
                .frame(width: 4, height: 18)
            Text(o.title)
                .font(.system(size: 13, weight: dim ? .regular : .semibold))
                .foregroundStyle(dim ? Theme.secondary : .white)
                .lineLimit(1)
            Spacer(minLength: 4)
            if !o.room.isEmpty {
                Text(o.room)
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.secondary)
                    .lineLimit(1)
            }
        }
        .padding(.horizontal, 8)
        .frame(height: 30)
        .background(RoundedRectangle(cornerRadius: 8)
            .fill(isNow ? Theme.dateBackground : Color.clear))
    }

    private var footer: some View {
        HStack {
            Button {
                ui.timetableDayOffset -= 1
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "arrow.left")
                    Text(Fmt.dayLabel(day(ui.timetableDayOffset - 1)))
                }
            }
            .buttonStyle(HoverButtonStyle())
            Spacer()
            Button {
                ui.timetableDayOffset += 1
            } label: {
                HStack(spacing: 6) {
                    Text(Fmt.dayLabel(day(ui.timetableDayOffset + 1)))
                    Image(systemName: "arrow.right")
                }
            }
            .buttonStyle(HoverButtonStyle())
        }
        .font(.system(size: 13, weight: .semibold))
        .foregroundStyle(Color(white: 0.9))
        .frame(height: 40)
    }
}
