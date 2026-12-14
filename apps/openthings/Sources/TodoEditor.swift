import SwiftUI

struct TodoEditor: View {
    @EnvironmentObject private var planner: Planner
    @Environment(\.dismiss) private var dismiss
    @State var draft: Todo
    var before: UUID?
    @State private var panel: Panel?
    @State private var willComplete = false
    @State private var deleting = false
    @FocusState private var focus: Field?
    private enum Field: Hashable { case title, notes, check(UUID) }
    private enum Panel: String, Identifiable { case when, deadline, tags, move; var id: String { rawValue } }
    private var existing: Bool { planner.book.todos.contains { $0.id == draft.id } }
    private var valid: Bool { !draft.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                HStack(alignment: .top, spacing: 9) {
                    Button { willComplete.toggle() } label: {
                        Image(systemName: (draft.completed != nil) != willComplete ? "checkmark.square.fill" : "square")
                            .foregroundStyle(.secondary)
                    }.accessibilityLabel("Mark Complete").padding(.top, 4)
                    VStack(alignment: .leading, spacing: 12) {
                        TextField("New To-Do", text: $draft.title, axis: .vertical)
                            .font(.system(size: 19)).focused($focus, equals: .title)
                            .accessibilityIdentifier("editor.title")
                        TextField("Notes", text: $draft.notes, axis: .vertical)
                            .lineLimit(2...).font(.system(size: 16)).lineSpacing(2)
                            .focused($focus, equals: .notes).accessibilityIdentifier("editor.notes")
                        checks
                        if draft.start != nil || draft.someday || draft.deadline != nil || !draft.tags.isEmpty {
                            badges
                        }
                    }
                    Button { dismiss() } label: {
                        Image(systemName: "xmark").font(.system(size: 16)).foregroundStyle(.secondary)
                            .frame(width: 32, height: 32).background(ThingsColor.surface, in: Circle())
                    }.accessibilityLabel("Cancel").accessibilityIdentifier("editor.cancel")
                }.padding(.top, 23).padding(.horizontal, 19)
            }
            .scrollDismissesKeyboard(.interactively)
            HStack(spacing: 22) {
                if existing {
                    Button {
                        planner.copyLink(for: draft.id)
                    } label: { Image(systemName: "link") }.accessibilityLabel("Copy To-Do Link")
                    Button { deleting = true } label: { Image(systemName: "trash") }.accessibilityLabel("Delete")
                }
                Spacer()
                control("When", icon: "calendar", panel: .when)
                control("Tags", icon: "tag", panel: .tags)
                Button { appendCheck() } label: { Image(systemName: "checklist") }
                    .accessibilityLabel("Checklist").accessibilityIdentifier("editor.checklist")
                control("Deadline", icon: "flag", panel: .deadline)
            }.font(.system(size: 19)).foregroundStyle(.secondary).padding(.horizontal, 24).padding(.vertical, 14)
            Divider()
            HStack {
                Button { panel = .move } label: {
                    let list = planner.book.parent(of: draft)
                    HStack(spacing: 6) {
                        ListIcon(list: list, size: 17)
                        Text(planner.book.title(list)).font(.subheadline).lineLimit(1)
                    }.foregroundStyle(.secondary)
                }.accessibilityIdentifier("editor.move")
                Spacer()
                Button("Save") { save() }
                    .buttonStyle(.borderedProminent).buttonBorderShape(.capsule)
                    .disabled(!valid).accessibilityIdentifier("editor.save")
            }
            .padding(.horizontal, 17).padding(.vertical, 11).background(ThingsColor.surface)
        }
        .onAppear { if !existing { focus = .title } }
        .presentationDetents([.fraction(0.51), .large])
        .presentationCornerRadius(26)
        .interactiveDismissDisabled(draft != planner.book.todos.first { $0.id == draft.id } && valid)
        .alert("Delete this to-do?", isPresented: $deleting) {
            Button("Move to Trash", role: .destructive) {
                planner.update([draft.id]) { $0.deleted = Date() }
                dismiss()
            }
            Button("Cancel", role: .cancel) {}
        }
        .sheet(item: $panel) { panel in
            switch panel {
            case .when, .deadline: DatePanel(todo: draft, deadline: panel == .deadline) { draft = $0 }
            case .tags: TagPanel(selected: draft.tags) { draft.tags = $0 }
            case .move: MovePanel(selection: [draft]) { list, heading in draft.file(in: list, under: heading) }
            }
        }
    }

    private func control(_ title: String, icon: String, panel: Panel) -> some View {
        Button { self.panel = panel } label: { Image(systemName: icon) }
            .accessibilityLabel(title).accessibilityIdentifier("editor." + panel.rawValue)
    }

    private var checks: some View {
        VStack(spacing: 0) {
            ForEach($draft.checks) { $check in
                HStack(spacing: 7) {
                    Button { check.checked.toggle() } label: {
                        Image(systemName: check.checked ? "checkmark.circle" : "circle")
                    }.accessibilityLabel("Toggle \(check.text)")
                    TextField("Checklist Item", text: $check.text)
                        .strikethrough(check.checked)
                        .foregroundStyle(check.checked ? Color.secondary : Color.primary)
                        .focused($focus, equals: .check(check.id))
                        .accessibilityIdentifier("editor.item")
                        .onSubmit { appendCheck() }
                    Menu {
                        Button("Move Up") { move(check.id, by: -1) }
                        Button("Move Down") { move(check.id, by: 1) }
                        Button("Remove", role: .destructive) {
                            let id = check.id
                            draft.checks.removeAll { $0.id == id }
                        }
                    } label: {
                        Image(systemName: "line.3.horizontal").foregroundStyle(.tertiary)
                    }.accessibilityLabel("Checklist Options")
                }
                .padding(.vertical, 10)
                .draggable(check.id.uuidString)
                .dropDestination(for: String.self) { values, _ in
                    guard let value = values.first, let source = UUID(uuidString: value),
                          let i = draft.checks.firstIndex(where: { $0.id == source }),
                          let j = draft.checks.firstIndex(where: { $0.id == check.id }) else { return false }
                    move(source, by: j - i)
                    return true
                }
                Divider()
            }
        }.font(.system(size: 16))
    }

    private var badges: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let date = draft.start {
                Button {
                    panel = .when
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: draft.evening ? "moon.fill" : "calendar")
                        Text(date, format: .dateTime.day().month(.abbreviated))
                        if let reminder = draft.reminder { Text(reminder, style: .time) }
                        if draft.rule != .never { Image(systemName: "repeat"); Text(draft.rule.rawValue) }
                    }
                }.accessibilityIdentifier("editor.schedule")
                    .accessibilityValue(date.formatted(.dateTime.weekday(.wide)))
            } else if draft.someday {
                Button("Someday", systemImage: "archivebox") { panel = .when }
            }
            if let due = draft.deadline {
                Button { panel = .deadline } label: {
                    Label(due.formatted(date: .abbreviated, time: .omitted), systemImage: "flag.fill")
                }.foregroundStyle(ThingsColor.flag)
                    .accessibilityIdentifier("editor.due")
                    .accessibilityValue(due.formatted(.dateTime.weekday(.wide)))
            }
            if !draft.tags.isEmpty {
                Button { panel = .tags } label: {
                    Text(draft.tags.joined(separator: " • "))
                        .padding(.horizontal, 9).padding(.vertical, 4)
                        .foregroundStyle(ThingsColor.tag)
                        .background(ThingsColor.tag.opacity(0.15), in: Capsule())
                }
            }
        }.font(.subheadline)
    }

    private func move(_ id: UUID, by delta: Int) {
        guard let i = draft.checks.firstIndex(where: { $0.id == id }) else { return }
        guard draft.checks.indices.contains(i + delta) else { return }
        let check = draft.checks.remove(at: i)
        draft.checks.insert(check, at: i + delta)
    }

    private func appendCheck() {
        let entry = Check(text: "")
        draft.checks.append(entry)
        focus = .check(entry.id)
    }

    private func save() {
        if planner.edit({ book in
            book.save(draft, before: before)
            if willComplete { book.complete(draft.id) }
        }) { dismiss() }
    }
}
