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
                        .accessibilityIdentifier("when.input")
                    if let parsed {
                        let dateOnly = deadline || Calendar.current.startOfDay(for: parsed) == parsed
                        Button(parsed.formatted(date: .complete, time: dateOnly ? .omitted : .shortened)) { apply(parsed) }
                            .accessibilityIdentifier("when.parsed")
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
                }.accessibilityIdentifier("when.clear")
            }
            .navigationTitle(deadline ? "Deadline" : "When")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        if let parsed { apply(parsed) }
                        else { apply(selectedDate, evening: !custom && value.evening) }
                    }
                        .accessibilityIdentifier("when.done")
                }
            }
        }
    }

    private var parsed: Date? {
        let text = input.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if let day = TaskBook.plannedDay(text, from: planner.today, after: deadline ? value.start : nil) {
            return day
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
                if !clean.isEmpty && !tags.contains(where: { $0.caseInsensitiveCompare(clean) == .orderedSame }) {
                    Button("Create “\(clean)”", systemImage: "plus") { create() }
                        .accessibilityIdentifier("tags.create")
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
        let tag = tags.first { $0.caseInsensitiveCompare(clean) == .orderedSame } ?? clean
        if !selected.contains(tag) { selected.append(tag) }
        input = ""
    }
}

struct MovePanel: View {
    @EnvironmentObject private var planner: Planner
    @Environment(\.dismiss) private var dismiss
    @Environment(\.verticalSizeClass) private var height
    @Environment(\.dynamicTypeSize) private var textSize
    @State private var query = ""
    @State private var searching = false
    @State private var unfolded: Set<UUID> = []
    @FocusState private var typing: Bool
    var selection: [Todo]
    var choose: (TaskList, UUID?) -> Void
    private var term: String { query.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Button {
                    searching.toggle()
                    if !searching { typing = false; query = "" }
                } label: {
                    Image(systemName: searching ? "xmark.circle.fill" : "magnifyingglass")
                        .foregroundStyle(.secondary).frame(width: 42, height: 46)
                }.accessibilityLabel(searching ? "Clear Search" : "Search").accessibilityIdentifier("move.search")
                Spacer()
                Button { dismiss() } label: {
                    Text("Cancel").font(.subheadline).foregroundStyle(.white.opacity(0.93))
                        .frame(minWidth: 56, minHeight: 44).contentShape(Rectangle())
                }
                .accessibilityIdentifier("move.cancel")
            }.overlay { Text("Move").font(.headline).allowsHitTesting(false) }
            if searching {
                TextField("Search projects, areas and headings", text: $query)
                    .focused($typing).onAppear { typing = true }
                    .submitLabel(.search).onSubmit { typing = false }
                    .autocorrectionDisabled().textInputAutocapitalization(.never)
                    .padding(10).background(.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 8))
                    .accessibilityIdentifier("move.query")
            }
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    if matches("Inbox") { destination(.smart(.inbox)) }
                    if matches("No Project") { destination(.smart(.anytime)) }
                    if term.isEmpty && planner.book.projects.contains(where: { $0.area == nil }) {
                        Divider().padding(.vertical, 10)
                    }
                    projects(area: nil)
                    ForEach(planner.book.areas) { area in
                        if matches(area.title) {
                            Divider().padding(.vertical, 10)
                            destination(.area(area.id))
                        }
                        projects(area: area.id)
                    }
                    if !term.isEmpty && !hasMatches {
                        Text("No destinations found").foregroundStyle(.secondary)
                            .accessibilityIdentifier("move.empty")
                            .frame(maxWidth: .infinity).padding(.top, 60)
                    }
                }.padding(.vertical, 10)
            }.scrollDismissesKeyboard(.interactively)
        }
        .foregroundStyle(.white)
        .buttonStyle(.plain)
        .padding(.horizontal, 18)
        .background(Color(red: 0.155, green: 0.167, blue: 0.20), in: RoundedRectangle(cornerRadius: 12))
        .shadow(color: .black.opacity(0.21), radius: 11, y: 3)
        .frame(maxWidth: 540)
        .padding(.horizontal, 18)
        .padding(.top, height == .compact || typing || textSize.isAccessibilitySize ? 12 : 68)
        .padding(.bottom, height == .compact || typing || textSize.isAccessibilitySize ? 12 : 94)
        .presentationBackground(.clear).presentationDragIndicator(.hidden)
        .environment(\.colorScheme, .dark)
    }

    @ViewBuilder private func projects(area: UUID?) -> some View {
        ProjectGroup(area: area, moving: true, searching: !term.isEmpty) { project in
            let matchingProject = matches(project.title)
            let headings = project.headings.filter { matches($0.title) }
            if matchingProject {
                HStack {
                    destination(.project(project.id))
                    if !project.headings.isEmpty {
                        Button {
                            withAnimation(.snappy) {
                                if unfolded.contains(project.id) { unfolded.remove(project.id) }
                                else { unfolded.insert(project.id) }
                            }
                        } label: {
                            Image(systemName: "chevron.down")
                                .rotationEffect(.degrees(unfolded.contains(project.id) ? 180 : 0))
                                .foregroundStyle(.secondary).frame(width: 42, height: 44)
                        }
                        .accessibilityLabel("Headings in " + project.title)
                        .accessibilityIdentifier("move.headings." + project.title)
                    }
                }
            }
            if !matchingProject && !headings.isEmpty {
                HStack(spacing: 8) {
                    ProjectDisc(id: project.id, size: 16, color: ThingsColor.blue)
                    Text(project.title).font(.subheadline.weight(.semibold))
                        .accessibilityIdentifier("move.context." + project.title)
                }
                .padding(.vertical, 7)
            }
            if unfolded.contains(project.id) || !term.isEmpty {
                ForEach(headings) { heading in
                    destination(.project(project.id), heading: heading).padding(.leading, 27)
                }
            }
        }
    }

    private func destination(_ list: TaskList, heading: Heading? = nil) -> some View {
        let loose = list == .smart(.anytime)
        let title = heading?.title ?? (loose ? "No Project" : planner.book.title(list))
        let current = !selection.isEmpty && selection.allSatisfy { todo in
            planner.book.parent(of: todo) == list && heading?.id == todo.heading
        }
        return Button {
            choose(list, heading?.id)
            dismiss()
        } label: {
            HStack(spacing: 9) {
                if heading != nil || loose {
                    Image(systemName: loose ? "xmark" : "text.alignleft").foregroundStyle(.secondary)
                        .frame(width: 23)
                } else if case .area = list {
                    Image(systemName: "shippingbox").font(.body.weight(.medium))
                        .foregroundStyle(Color(red: 0.62, green: 0.86, blue: 0.77)).frame(width: 23)
                } else if list == .smart(.inbox) {
                    Image(systemName: "tray.fill").foregroundStyle(.white.opacity(0.77)).frame(width: 23)
                } else {
                    ListIcon(list: list, size: 19).saturation(0.55).frame(width: 23)
                }
                Text(title).font(.body.weight(isArea(list) ? .semibold : .regular)).lineLimit(2).layoutPriority(1)
                Spacer()
                if current {
                    Image(systemName: "checkmark").font(.body.bold()).foregroundStyle(ThingsColor.blue)
                }
            }.frame(minHeight: 46).contentShape(Rectangle())
        }
        .accessibilityHint(current ? "" : "Move the selected to-dos here")
        .accessibilityLabel(heading == nil ? title : title + ", " + planner.book.title(list))
        .accessibilityValue(current ? "Current destination" : "")
        .accessibilityAddTraits(current ? .isSelected : [])
        .accessibilityIdentifier((heading == nil ? "list." : "move.heading.") + title)
    }

    private func isArea(_ list: TaskList) -> Bool {
        if case .area = list { return true }
        return false
    }

    private var hasMatches: Bool {
        matches("Inbox") || matches("No Project") ||
        planner.book.areas.contains { matches($0.title) } ||
        planner.book.projects.contains { project in
            matches(project.title) || project.headings.contains { matches($0.title) }
        }
    }

    private func matches(_ text: String) -> Bool { term.isEmpty || text.localizedCaseInsensitiveContains(term) }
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
    @State private var tag: String?
    @FocusState private var focus: Bool
    private var clean: String { query.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var lists: [TaskList] {
        guard tag == nil else { return [] }
        let book = planner.book
        let named = book.projects.map { TaskList.project($0.id) } + book.areas.map { TaskList.area($0.id) }
        return (Bucket.allCases.map(TaskList.smart) + named + book.tags.map(TaskList.tag))
            .filter { clean.isEmpty || book.title($0).localizedCaseInsensitiveContains(clean) }
    }

    var body: some View {
        NavigationStack {
            List {
                searchBar
                if let tag {
                    Button {
                        self.tag = nil
                    } label: {
                        Label(tag, systemImage: "xmark.circle.fill").font(.subheadline.weight(.medium))
                            .padding(.horizontal, 10).padding(.vertical, 5)
                            .foregroundStyle(ThingsColor.tag).background(ThingsColor.tag.opacity(0.14), in: Capsule())
                    }.buttonStyle(.plain).accessibilityLabel("Remove " + tag)
                        .accessibilityIdentifier("find.removeFilter")
                }
                if let route {
                    Button(clean.isEmpty ? "Open Copied To-Do Link" : "Open Link", systemImage: "link") {
                        open(route)
                    }.accessibilityIdentifier("find.openLink")
                }
                ForEach(lists, id: \.self) { item in
                    ListButton(list: item, inQuickFind: true) { sheet = nil; planner.path = [item] }
                }
                if !clean.isEmpty && tag == nil {
                    ForEach(planner.book.projects) { project in
                        ForEach(project.headings.filter { $0.title.localizedCaseInsensitiveContains(clean) }) { heading in
                            Button("\(project.title) › \(heading.title)") { sheet = nil; planner.path = [.project(project.id)] }
                        }
                    }
                }
                if !clean.isEmpty || tag != nil { results }
            }
            .listStyle(.plain).navigationTitle("Quick Find").navigationBarTitleDisplayMode(.inline)
            .scrollDismissesKeyboard(.interactively)
            .toolbar { Button("Cancel") { sheet = nil } }
        }.onAppear { focus = true }
    }

    private var searchBar: some View {
        HStack(spacing: 12) {
            Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
            TextField("Quick Find", text: $query).focused($focus).autocorrectionDisabled()
                .textInputAutocapitalization(.never).accessibilityIdentifier("find.input")
                .onSubmit { if !clean.isEmpty, let route { open(route) } else { focus = false } }
            if !query.isEmpty {
                Button { query = ""; deep = false } label: {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
                }.buttonStyle(.plain).accessibilityLabel("Clear Search").accessibilityIdentifier("find.clear")
            }
            Menu {
                Button("All Tags") { tag = nil }
                ForEach(planner.book.tags, id: \.self) { option in
                    Button {
                        tag = option
                        focus = false
                    } label: {
                        if option == tag { Label(option, systemImage: "checkmark") } else { Text(option) }
                    }.accessibilityIdentifier("find.filter." + option)
                }
            } label: {
                Image(systemName: tag == nil ? "tag" : "tag.fill").foregroundStyle(ThingsColor.tag)
                    .frame(width: 29, height: 35)
            }.buttonStyle(.plain).accessibilityLabel("Filter by Tag").accessibilityIdentifier("find.filter")
        }
    }

    @ViewBuilder private var results: some View {
        let tasks = planner.book.matching(clean, deep: deep, tag: tag)
        if !clean.isEmpty && !deep && route == nil {
            Button("Continue Search in Notes and Checklists") { deep = true }
        }
        ForEach(tasks) { item in
            TaskLine(item: item, list: .smart(.deadlines), inQuickFind: true,
                     open: { sheet = .editor(item, nil) }, toggle: { planner.edit { $0.complete(item.id) } })
        }
        if lists.isEmpty && tasks.isEmpty && (deep || tag != nil) && route == nil {
            ContentUnavailableView.search(text: clean.isEmpty ? (tag ?? "") : clean)
        }
    }

    private var route: ThingsWidgetData.Route? {
        if clean.isEmpty && tag == nil, let url = planner.copiedTaskLink {
            return ThingsWidgetData.Route(url: url)
        }
        guard !clean.isEmpty, let url = URL(string: clean) else { return nil }
        return ThingsWidgetData.Route(url: url)
    }

    private func open(_ link: ThingsWidgetData.Route) {
        sheet = nil
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(450))
            guard !Task.isCancelled else { return }
            planner.follow(link)
        }
    }
}
