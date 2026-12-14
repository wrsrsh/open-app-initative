import SwiftUI

/// Until onboarding finishes the starter workspace belongs to this view.
/// Edits use the same issue numbers, validation and activity log as the inbox.
struct StarterIssueList: View {
    @State var workspace: LinearWorkspace
    let finish: (LinearWorkspace) -> Void
    @State private var tab = "Active"
    @State private var tip = true
    @State private var editing: LinearIssue?
    @State private var sortByPriority = false
    @State private var onlyMine = false

    private var rows: [LinearIssue] {
        let scope: IssueScope = tab == "All issues" ? .all : tab == "Active" ? .active : .backlog
        let items = workspace.visible(scope).filter { !onlyMine || $0.assignee == workspace.me }
        return sortByPriority ? items : items.sorted { $0.created < $1.created }
    }

    var body: some View {
        let visible = rows
        VStack(alignment: .leading, spacing: 1) {
            HStack(spacing: 10) {
                Image(systemName: "sidebar.left").foregroundStyle(.secondary).accessibilityHidden(true)
                Label(workspace.name, systemImage: "square.grid.2x2.fill")
                    .font(.subheadline.weight(.medium)).lineLimit(1)
                Spacer(minLength: 4)
                TeamAvatar(person: workspace.member(workspace.me), size: 22)
            }
            .padding(.bottom, 5)
            HStack(spacing: 0) {
                ForEach(["All issues", "Active", "Backlog"], id: \.self) { name in
                    Button {
                        tab = name
                    } label: {
                        Text(name).font(.system(size: 14, weight: .medium))
                            .lineLimit(1).minimumScaleFactor(0.75)
                            .foregroundStyle(tab == name ? Color.primary : Color.secondary)
                            .padding(.horizontal, 9).frame(height: 29)
                            .background(tab == name ? LinearColor.fill : .clear, in: RoundedRectangle(cornerRadius: 6))
                    }
                    .frame(minHeight: 40)
                    .accessibilityIdentifier("segment." + name)
                    .accessibilityValue(tab == name ? "Selected" : "")
                }
                Button {
                    var item = workspace.newIssue()
                    if tab == "Backlog" { item.status = .backlog }
                    if onlyMine { item.assignee = workspace.me }
                    editing = item
                } label: { Image(systemName: "plus").frame(width: 34, height: 40) }
                .accessibilityLabel("New issue").accessibilityIdentifier("starter.new")
                Spacer(minLength: 4)
                Button {
                    onlyMine.toggle()
                } label: {
                    Image(systemName: onlyMine ? "line.3.horizontal.decrease.circle.fill" : "line.3.horizontal.decrease")
                        .foregroundStyle(onlyMine ? LinearColor.violet : .secondary)
                        .frame(width: 36, height: 40)
                }
                .accessibilityLabel("Assigned to me").accessibilityIdentifier("starter.filter")
                .accessibilityValue(onlyMine ? "On" : "Off")
                Menu {
                    Button("Creation order", systemImage: sortByPriority ? "calendar" : "checkmark") { sortByPriority = false }
                    Button("Priority", systemImage: sortByPriority ? "checkmark" : "chart.bar") { sortByPriority = true }
                } label: { Image(systemName: "slider.horizontal.3").frame(width: 36, height: 40) }
                    .accessibilityLabel("Order issues").accessibilityIdentifier("starter.order")
            }
            .font(.subheadline).buttonStyle(.plain)
            .padding(.horizontal, -10)
            summary(visible)
            if visible.isEmpty {
                Text(onlyMine ? "Nothing assigned to you in this view." : "No issues in this view.")
                    .foregroundStyle(.secondary).font(.subheadline).padding(.vertical)
                    .accessibilityIdentifier("starter.empty")
            }
            ForEach(visible.prefix(tip ? 2 : visible.count)) { row($0) }
            if tip {
                WorkspaceTip { tip = false }
                    .padding(.top, 3)
                ForEach(visible.dropFirst(2)) { row($0) }
            } else {
                Button { finish(workspace) } label: {
                    Text("Go to Inbox").font(.system(size: 16, weight: .medium))
                        .frame(maxWidth: .infinity, minHeight: 48)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .foregroundStyle(.white)
                .background(LinearColor.violet, in: RoundedRectangle(cornerRadius: 7))
                .padding(.top, 22)
                .accessibilityIdentifier("intro.inbox")
            }
        }
        .sheet(item: $editing) { issue in
            StarterIssueEditor(draft: issue, members: workspace.members) { value in
                if workspace.save(value) { editing = nil }
            }
        }
    }

    private func summary(_ issues: [LinearIssue]) -> some View {
        let state = issues.first?.status ?? (tab == "Backlog" ? .backlog : .todo)
        let grouped = issues.allSatisfy { $0.status == state }
        return HStack(spacing: 7) {
            if grouped { IssueStateIcon(value: state) }
            else { Image(systemName: "circle.grid.2x2").foregroundStyle(.secondary) }
            Text(grouped ? state.rawValue : "Issues")
            Text(issues.count.formatted()).foregroundStyle(.secondary)
            Spacer(minLength: 0)
        }
        .font(.subheadline.weight(.medium)).frame(minHeight: 36)
        .padding(.leading, 31)
        .background { LinearColor.fill.padding(.horizontal, -23) }
        .accessibilityElement(children: .combine)
    }

    private func row(_ item: LinearIssue) -> some View {
        HStack(spacing: 0) {
            Menu {
                ForEach(Priority.allCases) { priority in
                    Button(priority.rawValue) {
                        var copy = item
                        copy.priority = priority
                        workspace.save(copy)
                    }
                }
            } label: { PriorityBars(value: item.priority).frame(width: 32, height: 42) }
                .accessibilityLabel("Priority, " + item.priority.rawValue)
                .accessibilityIdentifier("starter.priority." + item.code)
            Menu {
                ForEach(Workflow.allCases) { state in
                    Button(state.rawValue) {
                        var copy = item
                        copy.status = state
                        workspace.save(copy)
                    }
                }
            } label: { IssueStateIcon(value: item.status).frame(width: 31, height: 42) }
                .accessibilityLabel("Status, " + item.status.rawValue)
                .accessibilityIdentifier("starter.status." + item.code)
            Button { editing = item } label: {
                Text(item.title).font(.subheadline).lineLimit(2)
                    .frame(maxWidth: .infinity, minHeight: 42, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel(item.title)
            .accessibilityIdentifier("starter.issue." + item.code)
            Menu {
                Button("Unassigned") { assign(item, to: nil) }
                ForEach(workspace.members) { person in
                    Button(person.name) { assign(item, to: person.id) }
                }
            } label: {
                TeamAvatar(person: workspace.member(item.assignee), size: 19)
                    .frame(width: 40, height: 42)
            }
            .accessibilityLabel(workspace.member(item.assignee)?.name ?? "Unassigned")
            .accessibilityIdentifier("starter.assignee." + item.code)
        }
        .buttonStyle(.plain).font(.subheadline)
        .padding(.horizontal, -10)
    }

    private func assign(_ issue: LinearIssue, to id: String?) {
        var copy = issue
        copy.assignee = id
        workspace.save(copy)
    }
}

private struct StarterIssueEditor: View {
    @Environment(\.dismiss) private var dismiss
    @State var draft: LinearIssue
    let members: [Person]
    let save: (LinearIssue) -> Void

    var body: some View {
        NavigationStack {
            Form {
                Section("Issue") {
                    TextField("Title", text: $draft.title)
                        .accessibilityIdentifier("starter.title")
                    TextField("Description", text: $draft.details, axis: .vertical)
                        .lineLimit(3...9).accessibilityIdentifier("starter.description")
                }
                Section {
                    Picker("Status", selection: $draft.status) {
                        ForEach(Workflow.allCases) { state in Text(state.rawValue).tag(state) }
                    }
                    Picker("Priority", selection: $draft.priority) {
                        ForEach(Priority.allCases) { priority in Text(priority.rawValue).tag(priority) }
                    }
                    Picker("Assignee", selection: $draft.assignee) {
                        Text("Unassigned").tag(nil as String?)
                        ForEach(members) { member in Text(member.name).tag(Optional(member.id)) }
                    }
                }
            }
            .navigationTitle(draft.code.isEmpty ? "New issue" : draft.code)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }.accessibilityIdentifier("starter.cancel")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save(draft) }
                        .disabled(draft.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                        .accessibilityIdentifier("starter.save")
                }
            }
        }
    }
}
