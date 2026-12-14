import SwiftUI

/// Open workspace has already saved the workspace. Every accepted edit is
/// durable before this view shows its new state or dismisses the editor.
struct StarterIssueList: View {
    @EnvironmentObject private var desk: LinearDesk
    private var workspace: LinearWorkspace { desk.workspace }
    let finish: () -> Void
    @State private var writeFailed = false
    @State private var filter = StarterIssueFilter()
    @State private var tip = true
    @State private var editing: LinearIssue?
    @State private var hiddenIssue: UUID?

    var body: some View {
        let visible = filter.items(in: workspace)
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
                ForEach(StarterTab.allCases) { tab in
                    Button {
                        filter.tab = tab
                        hiddenIssue = nil
                    } label: {
                        Text(tab.rawValue).font(.system(size: 14, weight: .medium))
                            .lineLimit(1).minimumScaleFactor(0.75)
                            .foregroundStyle(filter.tab == tab ? Color.primary : Color.secondary)
                            .padding(.horizontal, 9).frame(height: 29)
                            .background(filter.tab == tab ? LinearColor.fill : .clear, in: RoundedRectangle(cornerRadius: 6))
                    }
                    .frame(minHeight: 40)
                    .accessibilityIdentifier("segment." + tab.rawValue)
                    .accessibilityAddTraits(filter.tab == tab ? .isSelected : [])
                    .accessibilityValue(filter.tab == tab ? "Selected" : "")
                }
                Button {
                    editing = filter.draft(in: workspace)
                } label: { Image(systemName: "plus").frame(width: 34, height: 40) }
                .accessibilityLabel("New issue").accessibilityIdentifier("starter.new")
                Spacer(minLength: 4)
                Button {
                    filter.onlyMine.toggle()
                    hiddenIssue = nil
                } label: {
                    Image(systemName: filter.onlyMine ? "line.3.horizontal.decrease.circle.fill" : "line.3.horizontal.decrease")
                        .foregroundStyle(filter.onlyMine ? LinearColor.violet : .secondary)
                        .frame(width: 36, height: 40)
                }
                .accessibilityLabel("Assigned to me").accessibilityIdentifier("starter.filter")
                .accessibilityValue(filter.onlyMine ? "On" : "Off")
                Menu {
                    Button("Creation order", systemImage: filter.sortByPriority ? "calendar" : "checkmark") { filter.sortByPriority = false }
                    Button("Priority", systemImage: filter.sortByPriority ? "checkmark" : "chart.bar") { filter.sortByPriority = true }
                } label: { Image(systemName: "slider.horizontal.3").frame(width: 36, height: 40) }
                    .accessibilityLabel("Order issues").accessibilityIdentifier("starter.order")
            }
            .font(.subheadline).buttonStyle(.plain)
            .padding(.horizontal, -10)
            summary(visible)
            if let hiddenIssue, let item = workspace.issue(hiddenIssue) {
                recovery(for: item)
            }
            if visible.isEmpty {
                Text(filter.onlyMine ? "Nothing assigned to you in this view." : "No issues in this view.")
                    .foregroundStyle(.secondary).font(.subheadline).padding(.vertical)
                    .accessibilityIdentifier("starter.empty")
            }
            ForEach(visible.prefix(tip ? 2 : visible.count)) { row($0) }
            if tip {
                WorkspaceTip(tab: filter.tab, issues: workspace.activeIssues) { tip = false }
                    .padding(.horizontal, -10)
                ForEach(visible.dropFirst(2)) { row($0) }
            } else {
                Button(action: finish) {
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
        .alert("Couldn’t save the change", isPresented: $writeFailed) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("The issue is unchanged. Check your device’s storage and try again.")
        }
        .sheet(item: $editing) { issue in
            StarterIssueEditor(draft: issue, members: workspace.members) { value in
                guard save(value) else { return false }
                editing = nil
                return true
            }
        }
    }

    private func save(_ draft: LinearIssue) -> Bool {
        guard (try? desk.storeIssue(draft)) == true else { return false }
        hiddenIssue = filter.items(in: workspace).contains { $0.id == draft.id } ? nil : draft.id
        return true
    }

    private func recovery(for item: LinearIssue) -> some View {
        let destination = filter.revealing(item, in: workspace)
        let clearsMine = filter.onlyMine && !destination.onlyMine
        let action = clearsMine ? "Clear filter and open " : "Show in "
        return HStack(spacing: 6) {
            Button {
                filter = destination
                hiddenIssue = nil
            } label: {
                VStack(alignment: .leading, spacing: 3) {
                    Text("\(item.code) · \(item.status.rawValue)").font(.subheadline.weight(.medium))
                    Text(action + destination.tab.rawValue).font(.subheadline).foregroundStyle(LinearColor.violet)
                }
                .frame(maxWidth: .infinity, minHeight: 54, alignment: .leading).contentShape(Rectangle())
            }
            .accessibilityLabel("\(item.code), \(item.status.rawValue). \(action)\(destination.tab.rawValue)")
            .accessibilityIdentifier("starter.reveal")
            Button { hiddenIssue = nil } label: {
                Image(systemName: "xmark").foregroundStyle(.secondary).frame(width: 44, height: 44)
            }
            .accessibilityLabel("Dismiss").accessibilityIdentifier("starter.dismissChange")
        }
        .padding(.leading, 13)
        .buttonStyle(.plain)
        .background(LinearColor.violet.opacity(0.08), in: RoundedRectangle(cornerRadius: 8))
        .padding(.top, 6)
    }

    private func summary(_ issues: [LinearIssue]) -> some View {
        let state = issues.first?.status ?? (filter.tab == .backlog ? .backlog : .todo)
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
                        if !save(copy) { writeFailed = true }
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
                        if !save(copy) { writeFailed = true }
                    }
                    .accessibilityIdentifier("starter.change." + state.rawValue)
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
        if !save(copy) { writeFailed = true }
    }
}

private struct StarterIssueEditor: View {
    @Environment(\.dismiss) private var dismiss
    @State var draft: LinearIssue
    let members: [Person]
    let save: (LinearIssue) -> Bool
    @State private var writeFailed = false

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
            .alert("Couldn’t save the issue", isPresented: $writeFailed) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("Your changes are still in the editor. Check the title and device storage, then try again.")
            }
            .navigationTitle(draft.code.isEmpty ? "New issue" : draft.code)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }.accessibilityIdentifier("starter.cancel")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { if !save(draft) { writeFailed = true } }
                        .disabled(draft.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                        .accessibilityIdentifier("starter.save")
                }
            }
        }
    }
}
