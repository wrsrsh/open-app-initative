import SwiftUI

struct DatePanel: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var planner: Planner
    @State private var value: Todo
    @State private var selectedDate: Date
    @State private var custom = false
    @State private var input = ""
    let deadline: Bool
    let save: (Todo) -> Void

    init(todo: Todo, deadline: Bool, save: @escaping (Todo) -> Void) {
        _value = State(initialValue: todo)
        _selectedDate = State(initialValue: (deadline ? todo.deadline : todo.start) ?? Date())
        self.deadline = deadline
        self.save = save
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    TextField("Today, tomorrow, Friday…", text: $input)
                        .autocorrectionDisabled().onSubmit { if let parsed { apply(parsed) } }
                    if let parsed {
                        Button(parsed.formatted(date: .complete, time: .shortened)) { apply(parsed) }
                    }
                    Button { apply(planner.today) } label: {
                        Label("Today", systemImage: "star.fill").foregroundStyle(ThingsColor.star)
                    }.accessibilityIdentifier("when.today")
                    if !deadline {
                        Button { apply(planner.today, evening: true) } label: {
                            Label("This Evening", systemImage: "moon.fill").foregroundStyle(.indigo)
                        }.accessibilityIdentifier("when.evening")
                    }
                    Button { apply(planner.tomorrow()) } label: { Label("Tomorrow", systemImage: "sunrise") }
                        .accessibilityIdentifier("when.tomorrow")
                    if !deadline {
                        Button { value.plan(someday: true); finish() } label: {
                            Label("Someday", systemImage: "archivebox.fill")
                        }
                    }
                }
                if !deadline {
                    Section {
                        Toggle("Add Reminder", isOn: Binding(get: { value.reminder != nil }, set: { enabled in
                            let later = Calendar.current.date(byAdding: .hour, value: 1, to: Date()) ?? Date()
                            value.reminder = enabled ? later : nil
                        })).accessibilityIdentifier("when.reminder")
                        if value.reminder != nil {
                            HStack {
                                DatePicker("Time", selection: Binding(get: { value.reminder ?? Date() },
                                            set: { value.reminder = $0 }), displayedComponents: .hourAndMinute)
                                Menu {
                                    ForEach([8, 9, 12, 15, 18, 20], id: \.self) { hour in
                                        let time = Calendar.current.date(bySettingHour: hour, minute: 0, second: 0,
                                                                         of: selectedDate) ?? selectedDate
                                        Button(time.formatted(date: .omitted, time: .shortened)) { value.reminder = time }
                                            .accessibilityIdentifier("when.hour.\(hour)")
                                    }
                                } label: { Image(systemName: "clock").frame(width: 28, height: 30) }
                                    .accessibilityLabel("Common times").accessibilityIdentifier("when.quickTime")
                            }
                        }
                        Menu {
                            ForEach(RepeatRule.allCases) { rule in
                                Button { value.rule = rule } label: {
                                    if value.rule == rule { Label(rule.rawValue, systemImage: "checkmark") }
                                    else { Text(rule.rawValue) }
                                }
                            }
                        } label: {
                            HStack {
                                Label("Repeat", systemImage: "repeat").foregroundStyle(.primary)
                                Spacer()
                                Text(value.rule.rawValue).foregroundStyle(.secondary)
                                Image(systemName: "chevron.up.chevron.down").font(.caption).foregroundStyle(.secondary)
                            }.contentShape(Rectangle())
                        }.accessibilityIdentifier("when.repeat")
                        if value.rule != .never, let next = value.rule.next(after: value.repeatOrigin ?? selectedDate,
                                                              relativeTo: max(selectedDate, planner.today)) {
                            LabeledContent("Next occurrence") {
                                Text(next, format: .dateTime.month().day().year())
                            }.font(.subheadline).foregroundStyle(.secondary).accessibilityIdentifier("when.next")
                        }
                    }
                }
                Section {
                    DatePicker(deadline ? "Deadline" : "When", selection: $selectedDate, displayedComponents: .date)
                        .datePickerStyle(.graphical)
                        .onChange(of: selectedDate) { _, _ in custom = true; value.repeatOrigin = nil }
                }
                Button("Clear", role: .destructive) {
                    if deadline { value.deadline = nil } else { value.plan() }
                    finish()
                }
            }
            .navigationTitle(deadline ? "Deadline" : "When")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { apply(selectedDate, evening: !custom && value.evening) }
                        .accessibilityIdentifier("when.done")
                }
            }
        }
    }

    private var parsed: Date? {
        let text = input.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if text == "today" { return planner.today }
        if text == "tomorrow" { return planner.tomorrow() }
        if let index = Calendar.current.weekdaySymbols.firstIndex(where: { $0.lowercased() == text }) {
            return Calendar.current.nextDate(after: planner.today, matching: DateComponents(weekday: index + 1),
                                             matchingPolicy: .nextTime)
        }
        guard !text.isEmpty, let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.date.rawValue)
        else { return nil }
        return detector.firstMatch(in: text, range: NSRange(text.startIndex..., in: text))?.date
    }

    private func apply(_ date: Date, evening: Bool = false) {
        if deadline {
            value.deadline = Calendar.current.startOfDay(for: date)
            value.inbox = false
        } else {
            if !input.isEmpty && Calendar.current.startOfDay(for: date) != date { value.reminder = date }
            value.plan(date, evening: evening)
        }
        finish()
    }

    private func finish() { save(value); dismiss() }
}

struct TagPanel: View {
    @EnvironmentObject private var planner: Planner
    @Environment(\.dismiss) private var dismiss
    @State var selected: [String]
    @State private var input = ""
    var save: ([String]) -> Void
    private var clean: String { input.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var tags: [String] {
        Set(planner.book.tags + selected).sorted().filter { clean.isEmpty || $0.localizedCaseInsensitiveContains(clean) }
    }

    var body: some View {
        NavigationStack {
            List {
                TextField("Find or create a tag", text: $input).onSubmit { create() }
                    .accessibilityIdentifier("tags.input")
                if !clean.isEmpty && !tags.contains(clean) {
                    Button("Create “\(clean)”", systemImage: "plus") { create() }
                }
                ForEach(tags, id: \.self) { tag in
                    Button {
                        if selected.contains(tag) { selected.removeAll { $0 == tag } } else { selected.append(tag) }
                    } label: {
                        HStack {
                            Label(tag, systemImage: "tag")
                            Spacer()
                            if selected.contains(tag) { Image(systemName: "checkmark") }
                        }
                    }.accessibilityIdentifier("tag." + tag)
                }
            }.navigationTitle("Tags").navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done") { save(selected); dismiss() }.accessibilityIdentifier("tags.done")
                    }
                }
        }.presentationDetents([.medium, .large])
    }

    private func create() {
        guard !clean.isEmpty else { return }
        if !selected.contains(clean) { selected.append(clean) }
        input = ""
    }
}

struct MovePanel: View {
    @EnvironmentObject private var planner: Planner
    @Environment(\.dismiss) private var dismiss
    @State private var query = ""
    var choose: (TaskList, UUID?) -> Void

    var body: some View {
        NavigationStack {
            List {
                TextField("Search", text: $query)
                Button("Inbox", systemImage: "tray") { move(.smart(.inbox)) }
                Button("No Project", systemImage: "xmark") { move(.smart(.anytime)) }
                projects(area: nil)
                ForEach(planner.book.areas) { area in
                    Section {
                        if matches(area.title) {
                            ListButton(list: .area(area.id)) { move(.area(area.id)) }
                        }
                        projects(area: area.id)
                    }
                }
            }
            .listStyle(.plain).navigationTitle("Move").navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Cancel") { dismiss() }.accessibilityIdentifier("move.cancel") }
        }
        .preferredColorScheme(.dark).presentationDetents([.fraction(0.78), .large])
    }

    @ViewBuilder private func projects(area: UUID?) -> some View {
        ForEach(planner.book.projects.filter { $0.area == area }) { project in
            if matches(project.title) {
                ListButton(list: .project(project.id)) { move(.project(project.id)) }
            }
            if !query.isEmpty {
                ForEach(project.headings.filter { matches($0.title) }) { heading in
                    Button(heading.title) { move(.project(project.id), heading.id) }.padding(.leading, 26)
                }
            }
        }
    }

    private func matches(_ text: String) -> Bool { query.isEmpty || text.localizedCaseInsensitiveContains(query) }
    private func move(_ list: TaskList, _ heading: UUID? = nil) { choose(list, heading); dismiss() }
}

struct ListEditor: View {
    @EnvironmentObject private var planner: Planner
    @Environment(\.dismiss) private var dismiss
    @State private var name: String
    @State private var notes: String
    @State private var area: UUID?
    @FocusState private var active: Bool
    let action: PlannerSheet
    let title: String
    let project: Bool

    init(action: PlannerSheet, book: TaskBook) {
        self.action = action
        var areaID: UUID?
        var name = ""
        var notes = ""
        var isProject = false
        switch action {
        case .newProject(let parent): areaID = parent; title = "New Project"; isProject = true
        case .edit(.project(let id)):
            let item = book.projects.first { $0.id == id }
            areaID = item?.area
            name = item?.title ?? ""
            notes = item?.notes ?? ""
            title = "Edit Project"
            isProject = true
        case .edit(.area(let id)): name = book.title(.area(id)); title = "Edit Area"
        case .heading(_, let value): title = value == nil ? "New Heading" : "Edit Heading"; name = value?.title ?? ""
        default: title = "New Area"
        }
        project = isProject
        _name = State(initialValue: name)
        _notes = State(initialValue: notes)
        _area = State(initialValue: areaID)
    }

    var body: some View {
        NavigationStack {
            Form {
                TextField("Name", text: $name).focused($active).accessibilityIdentifier("list.name")
                if project {
                    TextField("Notes", text: $notes, axis: .vertical).lineLimit(4...12)
                    Picker("Area", selection: $area) {
                        Text("No Area").tag(nil as UUID?)
                        ForEach(planner.book.areas) { item in Text(item.title).tag(item.id as UUID?) }
                    }
                }
            }.navigationTitle(title).navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Save") { save() }.disabled(clean.isEmpty).accessibilityIdentifier("list.save")
                    }
                }
        }
        .presentationDetents([.medium, .large])
        .onAppear { active = true }
    }

    private var clean: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }
    private func save() {
        var open: TaskList?
        let success = planner.edit { book in
            switch action {
            case .newProject:
                let item = Project(title: clean, notes: notes, area: area)
                book.projects.append(item)
                open = .project(item.id)
            case .newArea:
                let item = Area(title: clean)
                book.areas.append(item)
                open = .area(item.id)
            case .edit(.project(let id)):
                if let i = book.projects.firstIndex(where: { $0.id == id }) {
                    book.projects[i].title = clean
                    book.projects[i].notes = notes
                    book.projects[i].area = area
                }
            case .edit(.area(let id)):
                if let i = book.areas.firstIndex(where: { $0.id == id }) { book.areas[i].title = clean }
            case .heading(let project, let value):
                if let i = book.projects.firstIndex(where: { $0.id == project }) {
                    if let j = book.projects[i].headings.firstIndex(where: { $0.id == value?.id }) {
                        book.projects[i].headings[j].title = clean
                    } else { book.projects[i].headings.append(Heading(title: clean)) }
                }
            default: break
            }
        }
        if success {
            dismiss()
            if let open { planner.path.append(open) }
        }
    }
}

struct QuickFind: View {
    @EnvironmentObject private var planner: Planner
    @Binding var sheet: PlannerSheet?
    @State private var query = ""
    @State private var deep = false
    @FocusState private var focus: Bool
    private var lists: [TaskList] {
        let book = planner.book
        let named = book.projects.map { TaskList.project($0.id) } + book.areas.map { TaskList.area($0.id) }
        return (Bucket.allCases.map(TaskList.smart) + named + book.tags.map(TaskList.tag))
            .filter { query.isEmpty || book.title($0).localizedCaseInsensitiveContains(query) }
    }

    var body: some View {
        NavigationStack {
            List {
                TextField("Quick Find", text: $query).focused($focus).autocorrectionDisabled()
                    .accessibilityIdentifier("find.input")
                ForEach(lists, id: \.self) { item in
                    ListButton(list: item) { sheet = nil; planner.path = [item] }
                }
                if !query.isEmpty {
                    ForEach(planner.book.projects) { project in
                        ForEach(project.headings.filter { $0.title.localizedCaseInsensitiveContains(query) }) { heading in
                            Button("\(project.title) › \(heading.title)") { sheet = nil; planner.path = [.project(project.id)] }
                        }
                    }
                    if !deep { Button("Continue Search in Notes and Checklists") { deep = true } }
                    let tasks = planner.book.todos.filter { $0.deleted == nil && $0.search(query, deep: deep) }
                    ForEach(tasks) { item in
                        TaskLine(item: item, list: .smart(.deadlines),
                                 open: { sheet = .editor(item, nil) }, toggle: { planner.edit { $0.complete(item.id) } })
                    }
                    if lists.isEmpty && tasks.isEmpty && deep { Text("No Matches").foregroundStyle(.secondary) }
                }
            }
            .listStyle(.plain).navigationTitle("Quick Find").navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Cancel") { sheet = nil } }
        }.onAppear { focus = true }
    }
}
