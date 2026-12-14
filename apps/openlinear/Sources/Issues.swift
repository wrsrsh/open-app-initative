import SwiftUI

struct IssueRow: View {
    @EnvironmentObject private var desk: LinearDesk
    var item: LinearIssue
    var showProject = true

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Menu {
                ForEach(Workflow.allCases) { value in
                    Button { desk.edit(item) { $0.status = value } } label: {
                        Label(value.rawValue, systemImage: value.icon)
                    }.accessibilityIdentifier("status." + value.rawValue)
                }
            } label: {
                IssueStateIcon(value: item.status).font(.system(size: 17, weight: .medium))
                    .frame(width: 26, height: 32).contentShape(Rectangle())
            }.accessibilityIdentifier("status." + item.code)
            Button { desk.show(.issue(item.id)) } label: {
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 6) {
                        Text(item.code).font(.system(size: 12, weight: .medium)).foregroundStyle(.secondary)
                        PriorityBars(value: item.priority).font(.caption)
                        if item.points > 0 { Text("·  \(item.points) pt").font(.caption).foregroundStyle(.secondary) }
                        if let due = item.due, !item.status.closed {
                            Text(due, format: .dateTime.month(.abbreviated).day())
                                .font(.caption).foregroundStyle(due < Date() ? Color.red : Color.secondary)
                        }
                        Spacer(minLength: 0)
                    }
                    Text(item.title).font(.system(size: 16, weight: .medium))
                        .foregroundStyle(.primary).lineLimit(2).multilineTextAlignment(.leading)
                    if (!item.labels.isEmpty || (showProject && item.project != nil)) && !item.status.closed {
                        HStack(spacing: 9) {
                            if showProject, let project = desk.workspace.project(item.project) {
                                Label(project.title, systemImage: project.icon).lineLimit(1)
                            }
                            ForEach(item.labels.prefix(2), id: \.self) { label in
                                HStack(spacing: 4) {
                                    Circle().fill(LinearColor.label(label)).frame(width: 7, height: 7)
                                    Text(label).lineLimit(1)
                                }
                            }
                        }.font(.system(size: 12)).foregroundStyle(.secondary)
                    }
                }
                .padding(.vertical, 7).frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
            }.buttonStyle(.plain).accessibilityIdentifier("issue." + item.code)
            Menu {
                Button("Unassigned") { desk.edit(item) { $0.assignee = nil } }
                ForEach(desk.workspace.members) { person in
                    Button(person.name) { desk.edit(item) { $0.assignee = person.id } }
                }
            } label: {
                TeamAvatar(person: desk.workspace.member(item.assignee), size: 24).frame(height: 34)
            }.accessibilityLabel("Assignee").accessibilityIdentifier("assignee." + item.code)
        }.padding(.vertical, 5)
        .contextMenu {
            Button(item.favorite ? "Remove from favorites" : "Favorite issue", systemImage: "star") {
                desk.edit(item) { $0.favorite.toggle() }
            }
            Button("Edit issue", systemImage: "pencil") { desk.modal = .create(item) }
            Button("Copy issue ID", systemImage: "doc.on.doc") { UIPasteboard.general.string = item.code }
            Button("Copy link", systemImage: "link") { UIPasteboard.general.string = desk.link(item.id) }
            Menu("Priority", systemImage: "chart.bar.fill") {
                ForEach(Priority.allCases) { priority in
                    Button(priority.rawValue) { desk.edit(item) { $0.priority = priority } }
                }
            }
        }
    }
}

struct IssuesPane: View {
    @EnvironmentObject private var desk: LinearDesk
    var title: String
    var scope: IssueScope
    var personal = false
    @State private var tab = "Assigned"
    @State private var filter = IssueFilter()
    @State private var filters = false
    @State private var board = false
    @State private var grouped = true
    @State private var saving: SavedIssueView?
    private let selectedView: UUID?

    init(title: String, scope: IssueScope, personal: Bool = false, view: SavedIssueView? = nil) {
        self.title = title
        self.scope = scope
        self.personal = personal
        selectedView = view?.id
        _filter = State(initialValue: view?.filter ?? IssueFilter())
        _board = State(initialValue: view?.board == true)
        _grouped = State(initialValue: view?.grouped ?? true)
    }

    private func saveView() {
        var item = desk.workspace.savedViews.first { $0.id == selectedView }
            ?? SavedIssueView(scope: current, filter: filter)
        item.filter = filter
        item.board = board
        item.grouped = grouped
        saving = item
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if personal {
                LinearTabs(labels: ["Assigned", "Created", "Subscribed", "Activity"], selected: $tab)
            }
            if filter != .init() || !personal {
                HStack(spacing: 15) {
                    if filter != .init() {
                        Button("Clear filters", systemImage: "xmark.circle") { filter = .init() }
                            .accessibilityIdentifier("issues.clear")
                    }
                    Spacer(minLength: 0)
                    Button(selectedView == nil ? "Save view" : "Edit view", systemImage: "bookmark") { saveView() }
                        .accessibilityIdentifier("issues.saveView")
                    if !personal { displayMenu }
                }
                .font(.subheadline).foregroundStyle(LinearColor.violet)
                .padding(.horizontal, 18).padding(.vertical, 8)
            }
            IssueCollection(scope: current, filter: filter, board: board, grouped: grouped)
        }
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                LinearTitle(title: title).frame(maxWidth: personal ? 180 : 145, alignment: .leading)
                    .accessibilityIdentifier(selectedView == nil ? "issues.title" : "issues.savedTitle")
            }.sharedBackgroundVisibility(.hidden)
            ToolbarItemGroup(placement: .topBarTrailing) {
                Button { add() } label: { Image(systemName: "plus") }
                    .accessibilityLabel("New Issue").accessibilityIdentifier("issues.new")
                Button { filters = true } label: { Image(systemName: "line.3.horizontal.decrease") }
                    .accessibilityLabel("Filter").accessibilityIdentifier("issues.filters")
                if personal { displayMenu }
            }
        }
        .sheet(isPresented: $filters) { IssueFilters(filter: $filter) }
        .sheet(item: $saving) { view in SaveViewPanel(draft: view) }
        .onChange(of: desk.workspace.savedViews.first { $0.id == selectedView }) { _, saved in
            if let saved {
                board = saved.board
                grouped = saved.grouped
                filter = saved.filter
            }
        }
    }

    // Pushed lists have a back control. Keep their layout chooser beside
    // filters so narrow screens never move it into a toolbar overflow menu.
    private var displayMenu: some View {
        Menu {
            Button(board ? "List" : "Board", systemImage: board ? "list.bullet" : "rectangle.split.3x1") {
                board.toggle()
            }
            if !board { Toggle("Group by status", isOn: $grouped) }
            Button(selectedView == nil ? "Save view" : "Edit view", systemImage: "bookmark") { saveView() }
        } label: {
            if personal {
                Image(systemName: "slider.horizontal.3")
            } else {
                Image(systemName: board ? "rectangle.split.3x1" : "slider.horizontal.3")
                    .frame(width: 38, height: 34).background(LinearColor.fill, in: Capsule())
            }
        }
        .accessibilityLabel("Display")
        .accessibilityValue(board ? "Board" : "List")
        .accessibilityIdentifier("issues.display")
    }

    private var current: IssueScope {
        guard personal else { return scope }
        switch tab {
        case "Created": return .created
        case "Subscribed": return .subscribed
        case "Activity": return .recent
        default: return .mine
        }
    }

    private func add() {
        switch current {
        case .project(let id): desk.newIssue(project: id)
        case .team(let id): desk.newIssue(team: id)
        case .children(let id): desk.newIssue(parent: id)
        case .triage: desk.newIssue(status: .triage)
        case .backlog: desk.newIssue(status: .backlog)
        case .mine: desk.newIssue(assign: true)
        case .cycle(let number):
            var item = desk.workspace.newIssue()
            item.cycle = number
            desk.modal = .create(item)
        case .label(let name):
            var item = desk.workspace.newIssue()
            item.labels = [name]
            desk.modal = .create(item)
        default: desk.newIssue()
        }
    }
}

struct IssueCollection: View {
    @EnvironmentObject private var desk: LinearDesk
    let scope: IssueScope
    var filter = IssueFilter()
    var board = false
    var grouped = true
    @State private var collapsed: Set<Workflow> = []
    private var items: [LinearIssue] { desk.workspace.visible(scope, filter: filter) }
    private var statuses: [Workflow] { [.doing, .review, .todo, .triage, .backlog, .done, .cancelled] }
    private var showProject: Bool {
        if case .project = scope { return false }
        return true
    }

    var body: some View {
        if board {
            ScrollView(.horizontal) {
                LazyHStack(alignment: .top, spacing: 14) {
                    ForEach(statuses) { status in
                        let entries = items.filter { $0.status == status }
                        VStack(alignment: .leading, spacing: 8) {
                            groupHeading(status, count: entries.count)
                            ScrollView {
                                LazyVStack {
                                    ForEach(entries) { item in
                                        IssueRow(item: item, showProject: showProject)
                                            .padding(.horizontal, 9).background(LinearColor.surface, in: RoundedRectangle(cornerRadius: 12))
                                            .draggable(item.id.uuidString)
                                    }
                                }
                            }
                        }
                        .frame(width: 287).contentShape(Rectangle())
                        .dropDestination(for: String.self) { keys, _ in
                            guard let key = keys.first, let id = UUID(uuidString: key), let item = desk.workspace.issue(id) else { return false }
                            desk.edit(item) { $0.status = status }
                            return true
                        }
                    }
                }.padding(.horizontal, 17).scrollTargetLayout()
            }.scrollTargetBehavior(.viewAligned)
        } else if items.isEmpty {
            ContentUnavailableView("No issues", systemImage: "circle.dashed")
        } else {
            List {
                if grouped {
                    ForEach(statuses) { status in
                        let entries = items.filter { $0.status == status }
                        if !entries.isEmpty {
                            Button {
                                if collapsed.contains(status) { collapsed.remove(status) } else { collapsed.insert(status) }
                            } label: { groupHeading(status, count: entries.count) }
                                .buttonStyle(.plain).listRowSeparator(.hidden)
                            if !collapsed.contains(status) { rows(entries) }
                        }
                    }
                } else { rows(items) }
            }.listStyle(.plain)
        }
    }

    private func groupHeading(_ status: Workflow, count: Int) -> some View {
        HStack(spacing: 9) {
            IssueStateIcon(value: status)
            Text(status.rawValue).font(.system(size: 14, weight: .semibold))
                .accessibilityIdentifier((board ? "board." : "group.") + status.rawValue)
            Text(String(count)).font(.caption).foregroundStyle(.secondary)
            Spacer()
            if !board {
                Image(systemName: collapsed.contains(status) ? "chevron.right" : "chevron.down")
                    .font(.caption2).foregroundStyle(.tertiary)
            }
        }.padding(.top, 9).contentShape(Rectangle())
    }

    @ViewBuilder private func rows(_ entries: [LinearIssue]) -> some View {
        ForEach(entries) { item in
            IssueRow(item: item, showProject: showProject)
                .listRowInsets(EdgeInsets(top: 0, leading: 14, bottom: 0, trailing: 18))
                .swipeActions(edge: .leading) {
                    Button(item.status.closed ? "Reopen" : "Done", systemImage: "checkmark.circle.fill") {
                        desk.edit(item) { $0.status = item.status.closed ? .todo : .done }
                    }.tint(LinearColor.violet)
                }
                .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                    Button("Delete", systemImage: "trash", role: .destructive) {
                        desk.change { $0.archiveIssue(item.id) }
                    }
                    Button("Favorite", systemImage: "star") { desk.edit(item) { $0.favorite.toggle() } }.tint(.orange)
                }
        }
    }
}

struct IssueFilters: View {
    @EnvironmentObject private var desk: LinearDesk
    @Environment(\.dismiss) private var dismiss
    @Binding var filter: IssueFilter

    var body: some View {
        NavigationStack {
            Form {
                TextField("Title, ID or text", text: $filter.query).accessibilityIdentifier("filter.query")
                Toggle("Open issues only", isOn: $filter.openOnly)
                Menu {
                    Button("Any Project") { filter.project = nil; filter.milestone = nil }
                    ForEach(desk.workspace.activeProjects) { project in
                        Button(project.title, systemImage: project.icon) { filter.project = project.id; filter.milestone = nil }
                    }
                } label: {
                    LabeledContent("Project", value: desk.workspace.project(filter.project)?.title ?? "Any Project")
                }.accessibilityIdentifier("filter.project")
                Menu {
                    Button("Anyone") { filter.assignee = nil }
                    ForEach(desk.workspace.members) { person in Button(person.name) { filter.assignee = person.id } }
                } label: {
                    LabeledContent("Assignee", value: desk.workspace.member(filter.assignee)?.name ?? "Anyone")
                }.accessibilityIdentifier("filter.assignee")
                Section("Status") {
                    ForEach(Workflow.allCases) { status in
                        Button {
                            if filter.states.contains(status) { filter.states.remove(status) } else { filter.states.insert(status) }
                        } label: {
                            HStack {
                                IssueStateIcon(value: status)
                                Text(status.rawValue)
                                Spacer()
                                if filter.states.contains(status) { Image(systemName: "checkmark") }
                            }
                        }.accessibilityIdentifier("filter." + status.rawValue)
                    }
                }
                Section("Priority") {
                    ForEach(Priority.allCases) { value in
                        Button {
                            if filter.priorities.contains(value) { filter.priorities.remove(value) } else { filter.priorities.insert(value) }
                        } label: {
                            HStack {
                                PriorityBars(value: value)
                                Text(value.rawValue)
                                Spacer()
                                if filter.priorities.contains(value) { Image(systemName: "checkmark") }
                            }
                        }
                    }
                }
                Section("Properties") {
                    Picker("Team", selection: $filter.team) {
                        Text("Any Team").tag(nil as String?)
                        ForEach(desk.workspace.teams) { item in Text(item.name).tag(item.id as String?) }
                    }
                    Picker("Label", selection: $filter.label) {
                        Text("Any Label").tag(nil as String?)
                        ForEach(desk.workspace.labels, id: \.self) { item in Text(item).tag(item as String?) }
                    }
                }
            }.navigationTitle("Filter").navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .topBarLeading) { Button("Reset") { filter = .init() } }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done") { dismiss() }.accessibilityIdentifier("filter.done")
                    }
                }
        }
    }
}
