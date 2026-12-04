import SwiftUI

enum EditorSection: String, CaseIterable, Identifiable {
    case setup = "Setup"
    case bells = "Bell times"
    case lessons = "Lessons"
    case subjects = "Subjects"
    case holidays = "Holidays"
    case alerts = "Alerts"
    case calendar = "Calendar"

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .setup: return "gearshape"
        case .bells: return "bell"
        case .lessons: return "tablecells"
        case .subjects: return "books.vertical"
        case .holidays: return "sun.max"
        case .alerts: return "app.badge"
        case .calendar: return "calendar"
        }
    }
}

struct TimetableEditorView: View {
    @EnvironmentObject var tt: TimetableStore
    @EnvironmentObject var ui: UIState
    @State private var section: EditorSection = .setup
    @State private var confirmReset = false
    @State private var importError: String?

    var body: some View {
        VStack(spacing: 14) {
            header
            HStack(alignment: .top, spacing: 14) {
                sidebar
                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        Text(section.rawValue)
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(.white)
                        content
                    }
                    .padding(16)
                    .frame(maxWidth: .infinity, alignment: .topLeading)
                }
                .scrollIndicators(.automatic)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Theme.card))
            }
        }
        .alert("Reset timetable?", isPresented: $confirmReset) {
            Button("Reset", role: .destructive) { tt.reset() }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Bell times, lessons, subjects and holidays go back to the starting example.")
        }
        .alert("Couldn't import", isPresented: Binding(get: { importError != nil },
                                                       set: { if !$0 { importError = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(importError ?? "")
        }
    }

    private var header: some View {
        HStack {
            Button {
                ui.showTimetableEditor = false
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "arrow.left")
                    Text("Done")
                }
                .font(.system(size: 13, weight: .semibold))
            }
            .buttonStyle(HoverButtonStyle())
            Spacer()
            Text("Timetable")
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(.white)
            Spacer()
            Menu {
                Button("Import…") { importError = tt.importJSON() }
                Button("Export…") { tt.exportJSON() }
                Divider()
                Button("Reset to example…") { confirmReset = true }
            } label: {
                Label("More", systemImage: "ellipsis.circle")
                    .font(.system(size: 13, weight: .semibold))
            }
            .menuStyle(.borderlessButton)
            .fixedSize()
        }
    }

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 2) {
            ForEach(EditorSection.allCases) { s in
                Button {
                    section = s
                } label: {
                    Label(s.rawValue, systemImage: s.icon)
                        .font(.system(size: 13, weight: .semibold))
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .buttonStyle(HoverButtonStyle(active: section == s))
            }
            Spacer()
        }
        .padding(8)
        .frame(width: 150)
        .frame(maxHeight: .infinity)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Theme.card))
    }

    @ViewBuilder
    private var content: some View {
        switch section {
        case .setup: SetupSection()
        case .bells: BellsSection()
        case .lessons: LessonsSection(goToSubjects: { section = .subjects })
        case .subjects: SubjectsSection()
        case .holidays: HolidaysSection()
        case .alerts: AlertsSection()
        case .calendar: CalendarSection()
        }
    }
}

// MARK: - Small building blocks

private struct FieldLabel: View {
    let text: String
    init(_ text: String) { self.text = text }
    var body: some View {
        Text(text).font(.system(size: 13, weight: .semibold))
    }
}

private struct Hint: View {
    let text: String
    init(_ text: String) { self.text = text }
    var body: some View {
        Text(text)
            .font(.system(size: 12))
            .foregroundStyle(Theme.secondary)
            .fixedSize(horizontal: false, vertical: true)
    }
}

private struct RowBox<Content: View>: View {
    @ViewBuilder var content: Content
    var body: some View {
        VStack(alignment: .leading, spacing: 6) { content }
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Color.white.opacity(0.05)))
    }
}

private struct DeleteButton: View {
    let help: String
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            Image(systemName: "trash").font(.system(size: 12, weight: .semibold))
        }
        .buttonStyle(HoverButtonStyle())
        .help(help)
        .accessibilityLabel(help)
    }
}

private func timeBinding(_ minutes: Binding<Int>) -> Binding<Date> {
    Binding(get: { Minutes.date(minutes.wrappedValue) },
            set: { minutes.wrappedValue = Minutes.from($0) })
}

// MARK: - Setup

private struct SetupSection: View {
    @EnvironmentObject var tt: TimetableStore
    @EnvironmentObject var prefs: Prefs

    var body: some View {
        let engine = tt.engine
        let today = Calendar.current.startOfDay(for: Date())

        ToggleRow(title: "Timetable reminders",
                  subtitle: "Alerts before lessons, and your next lesson in the menu bar",
                  isOn: $tt.config.enabled)

        ToggleRow(title: "I study online",
                  subtitle: "Add a link to each subject and get a Join button when the lesson starts",
                  isOn: $tt.config.studyOnline)

        LabeledPicker(title: "How your timetable repeats") {
            Picker("Cycle", selection: $tt.config.cycle) {
                Text("Same every week").tag(CycleType.weekly)
                Text("Week A / B").tag(CycleType.weekAB)
                Text("Day rotation").tag(CycleType.rotation)
            }
        }

        if tt.config.cycle == .rotation {
            Stepper(value: $tt.config.rotationLength, in: 2...20) {
                FieldLabel("Days in the rotation: \(tt.config.rotationLength)")
            }
            Hint("Only school days count. Weekends and holidays don't move the rotation on.")
        }

        VStack(alignment: .leading, spacing: 6) {
            FieldLabel("School days")
            HStack(spacing: 6) {
                ForEach(TimetableEngine.weekdayOrder, id: \.self) { wd in
                    let on = tt.config.schoolWeekdays.contains(wd)
                    Button {
                        if on { tt.config.schoolWeekdays.remove(wd) } else { tt.config.schoolWeekdays.insert(wd) }
                    } label: {
                        Text(String(TimetableEngine.weekdayNames[wd - 1].prefix(3)))
                            .font(.system(size: 12, weight: .semibold))
                            .frame(width: 44, height: 26)
                            .background(RoundedRectangle(cornerRadius: 7)
                                .fill(on ? Theme.accent.opacity(0.85) : Color.white.opacity(0.08)))
                            .foregroundStyle(on ? Color.black : Theme.text)
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(on ? .isSelected : [])
                }
            }
        }

        if tt.config.cycle == .weekAB {
            LabeledPicker(title: "This week is") {
                Picker("This week is", selection: Binding(
                    get: { engine.weekIndex(for: today) },
                    set: { tt.config.anchorDate = today; tt.config.anchorIndex = $0 })) {
                    Text("Week A").tag(0)
                    Text("Week B").tag(1)
                }
            }
        }

        if tt.config.cycle == .rotation {
            HStack {
                FieldLabel(engine.isSchoolDay(today) ? "Today is" : "The next school day is")
                Spacer()
                Picker("Rotation day", selection: Binding(
                    get: { engine.rotationIndex(for: today) },
                    set: { tt.config.anchorDate = today; tt.config.anchorIndex = $0 })) {
                    ForEach(0..<tt.config.rotationLength, id: \.self) { Text("Day \($0 + 1)").tag($0) }
                }
                .labelsHidden()
                .frame(width: 110)
            }
        }

        RowBox {
            if let key = engine.dayKey(for: today) {
                Hint("Today: \(engine.label(for: key))")
            } else {
                Hint(engine.isHoliday(today) ? "Today is a holiday." : "No school today.")
            }
            if let next = engine.nextLesson() {
                Hint("Next lesson: \(next.title), \(Fmt.dayLabel(next.start)) at \(Fmt.time(next.start, use24h: prefs.use24h))")
            }
        }
        .onChange(of: tt.config.cycle) { tt.syncDays() }
        .onChange(of: tt.config.rotationLength) { tt.syncDays() }
        .onChange(of: tt.config.schoolWeekdays) { tt.syncDays() }
    }
}

// MARK: - Bell times

private struct BellsSection: View {
    @EnvironmentObject var tt: TimetableStore
    @State private var selected: UUID?

    private var index: Int {
        tt.config.bellSchedules.firstIndex { $0.id == selected } ?? 0
    }

    var body: some View {
        if tt.config.bellSchedules.isEmpty {
            Button("Add bell times") { addSchedule(copying: nil) }
                .buttonStyle(HoverButtonStyle(active: true))
        } else {
            let si = index
            let schedule = tt.config.bellSchedules[si]
            let issues = tt.engine.validate(schedule)

            HStack(spacing: 8) {
                Picker("Bell times", selection: Binding(
                    get: { tt.config.bellSchedules[safe: index]?.id },
                    set: { selected = $0 })) {
                    ForEach(tt.config.bellSchedules) { Text($0.name).tag(Optional($0.id)) }
                }
                .labelsHidden()
                .frame(width: 160)
                TextField("Name", text: Binding(
                    get: { tt.config.bellSchedules[safe: si]?.name ?? "" },
                    set: { if tt.config.bellSchedules.indices.contains(si) { tt.config.bellSchedules[si].name = $0 } }))
                    .textFieldStyle(.roundedBorder)
                    .frame(width: 130)
                Spacer()
                Button { addSchedule(copying: nil) } label: { Image(systemName: "plus") }
                    .buttonStyle(HoverButtonStyle()).help("New bell times")
                Button { addSchedule(copying: schedule) } label: { Image(systemName: "plus.square.on.square") }
                    .buttonStyle(HoverButtonStyle()).help("Duplicate")
                if tt.config.bellSchedules.count > 1 {
                    DeleteButton(help: "Delete these bell times") { deleteSchedule(schedule.id) }
                }
            }
            Hint("Make extra bell times for days with different hours (e.g. a short Wednesday), then pick them per day in Lessons.")

            ForEach(schedule.slots.map(\.id), id: \.self) { id in
                SlotRow(slot: slotBinding(si, id),
                        issue: issues.first { $0.slotID == id }?.message,
                        onDelete: { tt.config.bellSchedules[si].slots.removeAll { $0.id == id } })
            }

            HStack(spacing: 6) {
                ForEach([SlotKind.lesson, .breakTime, .lunch, .registration, .other], id: \.self) { kind in
                    Button {
                        addSlot(kind, to: si)
                    } label: {
                        Label(kind.label, systemImage: "plus").font(.system(size: 12, weight: .semibold))
                    }
                    .buttonStyle(HoverButtonStyle())
                }
                Spacer()
                Button("Sort by time") {
                    tt.config.bellSchedules[si].slots.sort { $0.start < $1.start }
                }
                .buttonStyle(HoverButtonStyle())
                .font(.system(size: 12, weight: .semibold))
            }
        }
    }

    private func slotBinding(_ si: Int, _ id: UUID) -> Binding<Slot> {
        let fallback = Slot(kind: .lesson, name: "", start: 0, end: 0)
        return Binding(
            get: { tt.config.bellSchedules[safe: si]?.slots.first { $0.id == id } ?? fallback },
            set: { v in
                guard let j = tt.config.bellSchedules[safe: si]?.slots.firstIndex(where: { $0.id == id }) else { return }
                tt.config.bellSchedules[si].slots[j] = v
            })
    }

    private func addSlot(_ kind: SlotKind, to si: Int) {
        let slots = tt.config.bellSchedules[si].sortedSlots
        let start = slots.last?.end ?? 8 * 60 + 30
        let length: Int
        switch kind {
        case .lesson:
            let last = slots.last { $0.kind == .lesson }
            length = last.map { $0.end - $0.start }.flatMap { $0 > 0 ? $0 : nil } ?? 50
        case .breakTime: length = 15
        case .lunch: length = 40
        case .registration: length = 10
        case .other: length = 20
        }
        let lessons = slots.filter { $0.kind == .lesson }.count
        let name = kind == .lesson ? "Period \(lessons + 1)" : kind.label
        tt.config.bellSchedules[si].slots.append(
            Slot(kind: kind, name: name, start: start, end: min(start + length, 24 * 60 - 1)))
    }

    private func addSchedule(copying source: BellSchedule?) {
        var new: BellSchedule
        if let source {
            new = BellSchedule(name: source.name + " copy",
                               slots: source.slots.map { Slot(kind: $0.kind, name: $0.name, start: $0.start, end: $0.end) })
        } else {
            new = BellSchedule(name: "Bell times \(tt.config.bellSchedules.count + 1)", slots: [])
        }
        tt.config.bellSchedules.append(new)
        selected = new.id
    }

    private func deleteSchedule(_ id: UUID) {
        tt.config.bellSchedules.removeAll { $0.id == id }
        let fallback = tt.config.bellSchedules.first?.id
        for i in tt.config.days.indices where tt.config.days[i].bellScheduleID == id {
            tt.config.days[i].bellScheduleID = fallback
        }
        selected = fallback
    }
}

private struct SlotRow: View {
    @Binding var slot: Slot
    let issue: String?
    let onDelete: () -> Void

    var body: some View {
        RowBox {
            HStack(spacing: 8) {
                Picker("Kind", selection: $slot.kind) {
                    ForEach(SlotKind.allCases, id: \.self) { Text($0.label).tag($0) }
                }
                .labelsHidden()
                .frame(width: 118)
                TextField("Name", text: $slot.name)
                    .textFieldStyle(.roundedBorder)
                DatePicker("Starts", selection: timeBinding($slot.start), displayedComponents: .hourAndMinute)
                    .labelsHidden()
                    .datePickerStyle(.field)
                Text("–").foregroundStyle(Theme.secondary)
                DatePicker("Ends", selection: timeBinding($slot.end), displayedComponents: .hourAndMinute)
                    .labelsHidden()
                    .datePickerStyle(.field)
                DeleteButton(help: "Remove \(slot.name)", action: onDelete)
            }
            if let issue {
                Label(issue, systemImage: "exclamationmark.triangle.fill")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Theme.accent)
            }
        }
    }
}

// MARK: - Lessons

private struct LessonsSection: View {
    let goToSubjects: () -> Void
    @EnvironmentObject var tt: TimetableStore
    @EnvironmentObject var prefs: Prefs
    @State private var selectedKey: String?

    var body: some View {
        let engine = tt.engine
        let keys = engine.expectedKeys()
        let key = selectedKey.flatMap { keys.contains($0) ? $0 : nil }
            ?? engine.dayKey(for: Date()).flatMap { keys.contains($0) ? $0 : nil }
            ?? keys.first

        if tt.config.subjects.isEmpty {
            RowBox {
                Hint("Add your subjects first, then pick one for each period here.")
                Button("Add subjects") { goToSubjects() }
                    .buttonStyle(HoverButtonStyle(active: true))
                    .font(.system(size: 12, weight: .semibold))
            }
        }

        if let key, let di = tt.dayIndex(for: key) {
            let day = tt.config.days[di]
            let schedule = tt.config.schedule(day.bellScheduleID)

            HStack(spacing: 8) {
                Picker("Day", selection: Binding(get: { key }, set: { selectedKey = $0 })) {
                    ForEach(keys, id: \.self) { Text(engine.label(for: $0)).tag($0) }
                }
                .labelsHidden()
                .frame(width: 190)
                Picker("Bell times", selection: Binding(
                    get: { schedule?.id },
                    set: { tt.config.days[di].bellScheduleID = $0 })) {
                    ForEach(tt.config.bellSchedules) { Text($0.name).tag(Optional($0.id)) }
                }
                .labelsHidden()
                .frame(width: 150)
                .help("Which bell times this day uses")
                Spacer()
                Menu("Copy to…") {
                    Button("All other days") { copy(from: di, to: keys.filter { $0 != key }) }
                    Divider()
                    ForEach(keys.filter { $0 != key }, id: \.self) { other in
                        Button(engine.label(for: other)) { copy(from: di, to: [other]) }
                    }
                }
                .menuStyle(.borderlessButton)
                .fixedSize()
                .font(.system(size: 12, weight: .semibold))
            }

            let lessonSlots = schedule?.sortedSlots.filter { $0.kind == .lesson } ?? []
            if lessonSlots.isEmpty {
                Hint("These bell times have no lessons yet. Add some in Bell times.")
            }
            ForEach(lessonSlots) { slot in
                LessonRow(slot: slot, lesson: lessonBinding(di, slot.id))
            }
        } else if keys.isEmpty {
            Hint("Pick at least one school day in Setup.")
        }
    }

    private func lessonBinding(_ di: Int, _ slotID: UUID) -> Binding<Lesson> {
        let k = slotID.uuidString
        return Binding(
            get: { tt.config.days[safe: di]?.lessons[k] ?? Lesson() },
            set: { v in
                guard tt.config.days.indices.contains(di) else { return }
                if v == Lesson() { tt.config.days[di].lessons[k] = nil } else { tt.config.days[di].lessons[k] = v }
            })
    }

    private func copy(from di: Int, to keys: [String]) {
        tt.syncDays()
        let source = tt.config.days[di]
        for key in keys {
            guard let i = tt.dayIndex(for: key) else { continue }
            tt.config.days[i].bellScheduleID = source.bellScheduleID
            tt.config.days[i].lessons = source.lessons
        }
    }
}

private struct LessonRow: View {
    let slot: Slot
    @Binding var lesson: Lesson
    @EnvironmentObject var tt: TimetableStore
    @EnvironmentObject var prefs: Prefs

    var body: some View {
        let subject = tt.config.subject(lesson.subjectID)
        RowBox {
            HStack(spacing: 8) {
                RoundedRectangle(cornerRadius: 2)
                    .fill(subject.map { Color(hex: $0.colorHex) } ?? Color.white.opacity(0.15))
                    .frame(width: 4, height: 20)
                Text(Fmt.range(Minutes.date(slot.start), Minutes.date(slot.end), use24h: prefs.use24h))
                    .font(.system(size: 12, weight: .semibold).monospacedDigit())
                    .foregroundStyle(Theme.dateText)
                Text(slot.name)
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.secondary)
                    .lineLimit(1)
                Spacer()
                Picker("Subject", selection: $lesson.subjectID) {
                    Text("Free").tag(UUID?.none)
                    ForEach(tt.config.subjects) { Text($0.name).tag(Optional($0.id)) }
                }
                .labelsHidden()
                .frame(width: 170)
            }
            if subject != nil {
                HStack(spacing: 8) {
                    TextField(subject?.defaultRoom.isEmpty == false ? subject!.defaultRoom : "Room", text: $lesson.room)
                        .frame(width: 80)
                    TextField(subject?.defaultTeacher.isEmpty == false ? subject!.defaultTeacher : "Teacher", text: $lesson.teacher)
                        .frame(width: 130)
                    TextField("Bring… (e.g. PE kit)", text: $lesson.note)
                }
                .textFieldStyle(.roundedBorder)
                .font(.system(size: 12))
                if tt.config.studyOnline {
                    TextField(subject?.link.isEmpty == false ? subject!.link : "Lesson link for this lesson only",
                              text: $lesson.link)
                        .textFieldStyle(.roundedBorder)
                        .font(.system(size: 12))
                }
            }
        }
    }
}

// MARK: - Subjects

private struct SubjectsSection: View {
    @EnvironmentObject var tt: TimetableStore

    var body: some View {
        Hint(tt.config.studyOnline
             ? "Room, teacher and link here are the defaults. You can change them for a single lesson in Lessons."
             : "Room and teacher here are the defaults. You can change them for a single lesson in Lessons.")
        ForEach(tt.config.subjects.map(\.id), id: \.self) { id in
            let b = subjectBinding(id)
            RowBox {
                HStack(spacing: 8) {
                    ColorSwatch(hex: b.colorHex)
                    TextField("Subject", text: b.name)
                    TextField("Room", text: b.defaultRoom).frame(width: 80)
                    TextField("Teacher", text: b.defaultTeacher).frame(width: 130)
                    Button {
                        b.wrappedValue.alertsOn.toggle()
                    } label: {
                        Image(systemName: b.wrappedValue.alertsOn ? "bell.fill" : "bell.slash")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(b.wrappedValue.alertsOn ? Theme.accent : Theme.secondary)
                    }
                    .buttonStyle(HoverButtonStyle())
                    .help(b.wrappedValue.alertsOn ? "Alerts on for \(b.wrappedValue.name). Click to mute." : "Alerts muted for \(b.wrappedValue.name). Click to turn on.")
                    .accessibilityLabel(b.wrappedValue.alertsOn ? "Mute alerts" : "Turn alerts on")
                    DeleteButton(help: "Delete \(b.wrappedValue.name)") {
                        tt.config.subjects.removeAll { $0.id == id }
                    }
                }
                .textFieldStyle(.roundedBorder)
                if tt.config.studyOnline {
                    HStack(spacing: 8) {
                        Image(systemName: "link")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(Theme.secondary)
                            .frame(width: 18)
                        TextField("Lesson link (Zoom, Teams, Meet…)", text: b.link)
                            .textFieldStyle(.roundedBorder)
                    }
                }
            }
        }
        Button {
            let color = SubjectPalette.colors[tt.config.subjects.count % SubjectPalette.colors.count]
            tt.config.subjects.append(Subject(name: "New subject", colorHex: color))
        } label: {
            Label("Subject", systemImage: "plus").font(.system(size: 12, weight: .semibold))
        }
        .buttonStyle(HoverButtonStyle())
    }

    private func subjectBinding(_ id: UUID) -> Binding<Subject> {
        let fallback = Subject(name: "", colorHex: SubjectPalette.colors[0])
        return Binding(
            get: { tt.config.subjects.first { $0.id == id } ?? fallback },
            set: { v in
                guard let i = tt.config.subjects.firstIndex(where: { $0.id == id }) else { return }
                tt.config.subjects[i] = v
            })
    }
}

private struct ColorSwatch: View {
    @Binding var hex: String
    @State private var open = false

    var body: some View {
        Button { open.toggle() } label: {
            Circle().fill(Color(hex: hex)).frame(width: 18, height: 18)
                .overlay(Circle().strokeBorder(Color.white.opacity(0.3)))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Subject colour")
        .popover(isPresented: $open, arrowEdge: .bottom) {
            LazyVGrid(columns: Array(repeating: GridItem(.fixed(24), spacing: 8), count: 5), spacing: 8) {
                ForEach(SubjectPalette.colors, id: \.self) { c in
                    Button {
                        hex = c
                        open = false
                    } label: {
                        Circle().fill(Color(hex: c)).frame(width: 22, height: 22)
                            .overlay(Circle().strokeBorder(Color.white, lineWidth: c == hex ? 2 : 0))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(10)
        }
    }
}

// MARK: - Holidays

private struct HolidaysSection: View {
    @EnvironmentObject var tt: TimetableStore

    var body: some View {
        Hint("No lessons or alerts on these days. A day rotation skips them without moving on.")
        ForEach(tt.config.holidays.map(\.id), id: \.self) { id in
            let b = holidayBinding(id)
            RowBox {
                HStack(spacing: 8) {
                    TextField("Name", text: b.name).textFieldStyle(.roundedBorder)
                    DatePicker("From", selection: b.start, displayedComponents: .date)
                        .datePickerStyle(.field)
                    DatePicker("To", selection: b.end, displayedComponents: .date)
                        .datePickerStyle(.field)
                    DeleteButton(help: "Delete \(b.wrappedValue.name)") {
                        tt.config.holidays.removeAll { $0.id == id }
                    }
                }
                .font(.system(size: 12))
            }
        }
        Button {
            let today = Calendar.current.startOfDay(for: Date())
            let end = Calendar.current.date(byAdding: .day, value: 6, to: today) ?? today
            tt.config.holidays.append(Holiday(name: "Holiday", start: today, end: end))
        } label: {
            Label("Holiday", systemImage: "plus").font(.system(size: 12, weight: .semibold))
        }
        .buttonStyle(HoverButtonStyle())
    }

    private func holidayBinding(_ id: UUID) -> Binding<Holiday> {
        let fallback = Holiday(name: "", start: Date(), end: Date())
        return Binding(
            get: { tt.config.holidays.first { $0.id == id } ?? fallback },
            set: { v in
                guard let i = tt.config.holidays.firstIndex(where: { $0.id == id }) else { return }
                tt.config.holidays[i] = v
            })
    }
}

// MARK: - Alerts

private struct AlertsSection: View {
    @EnvironmentObject var tt: TimetableStore
    @EnvironmentObject var prefs: Prefs
    @State private var permission: NotificationManager.Permission?
    @State private var testSent = false

    var body: some View {
        let a = $tt.config.alerts

        RowBox {
            HStack(spacing: 8) {
                Circle()
                    .fill(permission == .allowed ? Theme.green : Theme.accent)
                    .frame(width: 8, height: 8)
                Text(permissionText)
                    .font(.system(size: 13, weight: .semibold))
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 8)
                Button(testSent ? "Sent, arriving in 5 s" : "Send test alert") { sendTest() }
                    .buttonStyle(HoverButtonStyle())
                    .font(.system(size: 12, weight: .semibold))
                    .disabled(testSent)
            }
            if let permission, permission != .allowed {
                Hint("Open System Settings › Notifications › Nudge and turn on Allow notifications, with alert style Banners or Alerts.")
                Button("Open Notification Settings") { NotificationManager.shared.openSystemSettings() }
                    .buttonStyle(HoverButtonStyle(active: true))
                    .font(.system(size: 12, weight: .semibold))
            }
        }
        .onAppear(perform: refreshPermission)
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            refreshPermission()
        }

        Stepper(value: a.leadMinutes, in: 0...30) {
            VStack(alignment: .leading, spacing: 2) {
                FieldLabel(tt.config.alerts.leadMinutes == 0
                           ? "Remind me when each lesson starts"
                           : "Remind me \(tt.config.alerts.leadMinutes) min before each lesson")
                Hint("Set to 0 to be reminded right at the start.")
            }
        }
        if tt.config.alerts.leadMinutes > 0 {
            ToggleRow(title: "Also when the lesson starts", subtitle: nil, isOn: a.alertAtStart)
        }
        ToggleRow(title: "Free periods too", subtitle: "Remind me about periods with no subject",
                  isOn: a.remindFreePeriods)
        ToggleRow(title: "Before a break ends", subtitle: "Break and lunch", isOn: a.beforeBreakEnds)
        if tt.config.alerts.beforeBreakEnds {
            Stepper(value: a.breakLeadMinutes, in: 1...15) {
                FieldLabel("\(tt.config.alerts.breakLeadMinutes) min before it ends")
            }
        }

        VStack(alignment: .leading, spacing: 8) {
            FieldLabel("Show in alerts")
            HStack(spacing: 16) {
                Toggle("Room", isOn: a.showRoom)
                Toggle("Teacher", isOn: a.showTeacher)
                Toggle("What to bring", isOn: a.showNote)
            }
            .toggleStyle(.checkbox)
            .font(.system(size: 13))
        }

        HStack {
            ToggleRow(title: "Morning", subtitle: "Today's first lesson", isOn: a.morningFirstLesson)
            DatePicker("Morning time", selection: timeBinding(a.morningTime), displayedComponents: .hourAndMinute)
                .labelsHidden().datePickerStyle(.field)
                .disabled(!tt.config.alerts.morningFirstLesson)
        }
        HStack {
            ToggleRow(title: "Evening", subtitle: "Tomorrow's lessons and what to pack", isOn: a.eveningTomorrow)
            DatePicker("Evening time", selection: timeBinding(a.eveningTime), displayedComponents: .hourAndMinute)
                .labelsHidden().datePickerStyle(.field)
                .disabled(!tt.config.alerts.eveningTomorrow)
        }

        VStack(alignment: .leading, spacing: 8) {
            FieldLabel("Motivational quotes")
            HStack {
                ToggleRow(title: "Every morning", subtitle: "Before the first lesson", isOn: a.morningQuote)
                Stepper(value: a.quoteLeadMinutes, in: 0...60, step: 5) {
                    Text("\(tt.config.alerts.quoteLeadMinutes) min before")
                        .font(.system(size: 12)).foregroundStyle(Theme.secondary)
                }
                .disabled(!tt.config.alerts.morningQuote)
                .fixedSize()
            }
            ToggleRow(title: "Fridays", subtitle: "After the last lesson", isOn: a.fridayQuote)
            ToggleRow(title: "Before holidays", subtitle: "After the last lesson of term", isOn: a.holidayQuote)
        }

        SoundPicker(selection: a.sound)
            .frame(maxWidth: 280, alignment: .leading)


        if let next = tt.engine.nextLesson() {
            let alerts = tt.config.alerts
            let details = TimetableAlertBuilder.detailLine(next, alerts)
            RowBox {
                Hint("Preview")
                Text(alerts.leadMinutes > 0 ? "Next: \(next.title) in \(alerts.leadMinutes) min" : "\(next.title) starts now")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(.white)
                Text("Starts at \(Fmt.time(next.start, use24h: prefs.use24h))" + (details.isEmpty ? "" : " · " + details))
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.secondary)
            }
        }
        if !tt.config.enabled {
            Hint("Timetable reminders are off. Turn them on in Setup.")
        }
    }

    private var permissionText: String {
        switch permission {
        case .allowed: return "Notifications are allowed"
        case .denied: return "macOS is blocking Nudge's notifications"
        case .quiet: return "Notifications allowed, but banners are off"
        case .notAsked, .none: return "Checking notifications…"
        }
    }

    private func refreshPermission() {
        NotificationManager.shared.checkPermission { permission = $0 }
    }

    private func sendTest() {
        let alerts = tt.config.alerts
        if let next = tt.engine.nextLesson() {
            let details = TimetableAlertBuilder.detailLine(next, alerts)
            NotificationManager.shared.sendTest(
                title: "Test · Next: \(next.title)",
                body: "Starts \(Fmt.dayLabel(next.start)) at \(Fmt.time(next.start, use24h: prefs.use24h))"
                    + (details.isEmpty ? "" : " · " + details),
                sound: alerts.sound)
        } else {
            NotificationManager.shared.sendTest(title: "Test alert from Nudge",
                                                body: "Lesson alerts will look like this.",
                                                sound: alerts.sound)
        }
        testSent = true
        refreshPermission()
        DispatchQueue.main.asyncAfter(deadline: .now() + 6) { testSent = false }
    }
}

// MARK: - Calendar

private struct CalendarSection: View {
    @EnvironmentObject var tt: TimetableStore
    @EnvironmentObject var prefs: Prefs
    @ObservedObject private var sync = CalendarSync.shared
    @State private var denied = CalendarSync.shared.accessDenied

    var body: some View {
        Hint("Adds your lessons to a calendar called “Nudge” in the Calendar app. If your default calendar is in iCloud, they show up on your iPhone too. Nudge only changes events in that calendar.")

        ToggleRow(title: "Show in Calendar", subtitle: status, isOn: Binding(
            get: { prefs.calendarSync && sync.hasAccess },
            set: { on in setOn(on) }))

        if denied {
            RowBox {
                Hint("macOS is blocking Nudge from Calendar. Allow Nudge in System Settings › Privacy & Security › Calendars, then turn this on again.")
                Button("Open Privacy Settings") { sync.openPrivacySettings() }
                    .buttonStyle(HoverButtonStyle(active: true))
                    .font(.system(size: 12, weight: .semibold))
            }
        }

        Group {
            ToggleRow(title: "Lessons", subtitle: tt.config.enabled ? nil : "Turn the timetable on in Setup first",
                      isOn: $prefs.calendarLessons)
            ToggleRow(title: "Breaks and lunch", subtitle: nil, isOn: $prefs.calendarBreaks)
                .disabled(!prefs.calendarLessons)
            ToggleRow(title: "Planned reminders", subtitle: "Reminders with a time, as 15-minute events",
                      isOn: $prefs.calendarReminders)
            Stepper(value: $prefs.calendarWeeks, in: 1...12) {
                FieldLabel("\(prefs.calendarWeeks) week\(prefs.calendarWeeks == 1 ? "" : "s") ahead")
            }
            Button {
                sync.sync()
            } label: {
                Label("Sync now", systemImage: "arrow.triangle.2.circlepath")
                    .font(.system(size: 12, weight: .semibold))
            }
            .buttonStyle(HoverButtonStyle())
        }
        .disabled(!(prefs.calendarSync && sync.hasAccess))
    }

    private var status: String {
        if let e = sync.lastError { return "Problem: \(e)" }
        guard prefs.calendarSync && sync.hasAccess else { return "Off" }
        if let last = sync.lastSynced {
            return Date().timeIntervalSince(last) < 60
                ? "Synced just now"
                : "Synced " + RelativeDateTimeFormatter().localizedString(for: last, relativeTo: Date())
        }
        return "On"
    }

    private func setOn(_ on: Bool) {
        guard on else { prefs.calendarSync = false; return }
        sync.requestAccess { granted in
            denied = !granted
            prefs.calendarSync = granted
            if granted { sync.sync() }
        }
    }
}
