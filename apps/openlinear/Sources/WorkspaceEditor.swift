import SwiftUI

struct ProjectComposer: View {
    @EnvironmentObject private var desk: LinearDesk
    @Environment(\.dismiss) private var dismiss
    @State var draft: LinearProject
    @FocusState private var editing: Bool
    private var book: LinearWorkspace { desk.workspace }
    private var existing: Bool { book.project(draft.id) != nil }
    private var validDates: Bool {
        if let a = draft.start, let b = draft.target { return b >= a }
        return true
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack(spacing: 12) {
                        Menu {
                            ForEach(["cube", "checklist", "leaf.fill", "lightbulb.fill", "paintbrush", "calendar",
                                     "iphone", "swift", "paperplane.fill", "chart.bar.fill"], id: \.self) { name in
                                Button(name, systemImage: name) { draft.icon = name }
                            }
                        } label: { Image(systemName: draft.icon).font(.title3).foregroundStyle(.teal) }
                            .accessibilityLabel("Choose icon")
                        TextField("Project name", text: $draft.title).font(.headline).focused($editing)
                            .accessibilityIdentifier("project.name")
                    }
                    TextField("Short summary", text: $draft.summary, axis: .vertical).lineLimit(2...5)
                        .accessibilityIdentifier("project.summary")
                }
                Section("Properties") {
                    Picker("Team", selection: $draft.team) {
                        ForEach(book.teams) { team in Text(team.name).tag(team.id) }
                    }
                    Picker("Status", selection: $draft.phase) {
                        ForEach(ProjectPhase.allCases) { value in Text(value.rawValue).tag(value) }
                    }
                    Picker("Priority", selection: $draft.priority) {
                        ForEach(Priority.allCases) { value in Text(value.rawValue).tag(value) }
                    }
                    Picker("Lead", selection: $draft.lead) {
                        Text("Unassigned").tag(nil as String?)
                        ForEach(book.members) { member in Text(member.name).tag(member.id as String?) }
                    }
                    Picker("Initiative", selection: $draft.initiative) {
                        Text("None").tag(nil as String?)
                        ForEach(book.initiatives, id: \.self) { item in Text(item).tag(item as String?) }
                    }
                    OptionalDate(name: "Start date", date: $draft.start)
                    OptionalDate(name: "Target date", date: $draft.target)
                    if !validDates { Text("Choose a target date on or after the start date.").font(.caption).foregroundStyle(.red) }
                }
                Section("Description") {
                    TextField("Add details…", text: $draft.overview, axis: .vertical).lineLimit(4...)
                }
            }
            .navigationTitle(existing ? "Edit project" : "New project").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(existing ? "Save" : "Create") {
                        let new = !existing
                        guard desk.save(draft) else { return }
                        dismiss()
                        if new { desk.show(.project(draft.id)) }
                    }
                    .disabled(draft.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || !validDates)
                    .accessibilityIdentifier("project.save")
                }
            }
        }.onAppear { if !existing { editing = true } }
    }
}

private struct OptionalDate: View {
    let name: String
    @Binding var date: Date?
    var body: some View {
        Toggle(name, isOn: Binding(get: { date != nil }, set: { date = $0 ? Calendar.current.startOfDay(for: Date()) : nil }))
        if date != nil {
            DatePicker(name, selection: Binding(get: { date ?? Date() }, set: { date = $0 }), displayedComponents: .date)
        }
    }
}

struct WorkspaceEditor: View {
    @EnvironmentObject private var desk: LinearDesk
    @Environment(\.dismiss) private var dismiss
    let action: LinearModal
    @State private var name = ""
    @State private var bodyText = ""
    @State private var code = ""
    @State private var date: Date?
    @State private var health = Health.onTrack
    @State private var problem = ""

    private var title: String {
        switch action {
        case .milestone(_, let existing): existing == nil ? "New milestone" : "Edit milestone"
        case .document(_, let existing): existing == nil ? "New document" : "Edit document"
        case .update: "Post update"
        case .newTeam: "New team"
        case .newMember: "Add teammate"
        case .newInitiative: "New initiative"
        default: "Appearance"
        }
    }

    private var clean: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var slug: String { LinearWorkspace.identifier(code.isEmpty ? clean : code) }

    var body: some View {
        NavigationStack {
            Form {
                switch action {
                case .update:
                    Picker("Health", selection: $health) {
                        ForEach(Health.allCases) { state in
                            Label(state.rawValue, systemImage: state.icon).tag(state)
                        }
                    }.accessibilityIdentifier("workspace.health")
                    TextField("Share a project update…", text: $name, axis: .vertical).lineLimit(5...)
                        .accessibilityIdentifier("workspace.name")
                case .milestone:
                    nameField
                    OptionalDate(name: "Target date", date: $date)
                case .document:
                    nameField
                    TextField("Write a document…", text: $bodyText, axis: .vertical).lineLimit(10...)
                        .accessibilityIdentifier("workspace.text")
                case .newTeam:
                    nameField
                    TextField("Identifier", text: $code).textInputAutocapitalization(.characters)
                    if !slug.isEmpty { LabeledContent("First issue", value: slug + "-1") }
                case .newMember:
                    Section { nameField } footer: {
                        Text("This person is a local assignee. No invitation will be sent.")
                    }
                case .theme:
                    Picker("Theme", selection: Binding(get: { desk.workspace.theme }, set: { theme in desk.change { $0.theme = theme } })) {
                        ForEach(["System", "Light", "Dark"], id: \.self) { label in Text(label).tag(label) }
                    }.pickerStyle(.inline)
                default: nameField
                }
                if !problem.isEmpty { Text(problem).foregroundStyle(.red) }
            }.navigationTitle(title).navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Save") { save() }
                            .disabled(clean.isEmpty && action.id != "theme")
                            .accessibilityIdentifier("workspace.save")
                    }
                }
        }
        .presentationDetents([.medium, .large])
        .onAppear {
            switch action {
            case .document(_, let note): name = note?.title ?? ""; bodyText = note?.body ?? ""
            case .milestone(_, let value): name = value?.title ?? ""; date = value?.target
            default: break
            }
        }
    }

    private var nameField: some View {
        TextField("Name", text: $name).accessibilityIdentifier("workspace.name")
    }

    private func save() {
        problem = ""
        let saved = desk.change { book in
            switch action {
            case .newTeam:
                if !book.addTeam(clean, prefix: slug) { problem = "Use a unique team identifier with letters or numbers." }
            case .newMember:
                if book.members.contains(where: { $0.name.caseInsensitiveCompare(clean) == .orderedSame }) {
                    problem = "This name is already in use."
                } else {
                    book.members.append(.init(id: UUID().uuidString, name: clean, hue: Double.random(in: 0...1)))
                }
            case .newInitiative:
                if book.initiatives.contains(clean) { problem = "Choose a different name." }
                else { book.initiatives.append(clean) }
            case .milestone(let id, let original):
                guard var project = book.project(id) else { return }
                let item = Milestone(id: original?.id ?? UUID(), title: clean, target: date)
                if let i = project.milestones.firstIndex(where: { $0.id == item.id }) { project.milestones[i] = item }
                else { project.milestones.append(item) }
                book.save(project)
            case .document(let id, let original):
                guard var project = book.project(id) else { return }
                let item = ProjectNote(id: original?.id ?? UUID(), title: clean, body: bodyText)
                if let i = project.documents.firstIndex(where: { $0.id == item.id }) { project.documents[i] = item }
                else { project.documents.append(item) }
                book.save(project)
            case .update(let id):
                guard var project = book.project(id) else { return }
                project.updates.insert(.init(author: book.me, health: health, text: clean), at: 0)
                book.save(project)
            default: break
            }
        }
        if saved && problem.isEmpty { dismiss() }
    }
}
