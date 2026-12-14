import SwiftUI

struct ProjectDirectory: View {
    @EnvironmentObject private var desk: LinearDesk
    var initiative: String?
    var team: String?
    @State private var selection = "Active"
    @State private var overview = "Projects"
    @State private var alphabetical = false
    private var book: LinearWorkspace { desk.workspace }
    private var projects: [LinearProject] {
        book.activeProjects.filter {
            guard (initiative == nil || $0.initiative == initiative), (team == nil || $0.team == team) else { return false }
            if initiative != nil { return true }
            switch selection {
            case "Active": return $0.phase == .progress || $0.phase == .planned || $0.phase == .paused
            case "Completed": return $0.phase == .completed
            default: return true
            }
        }.sorted { first, second in
            if alphabetical { return first.title.localizedStandardCompare(second.title) == .orderedAscending }
            if first.favorite != second.favorite { return first.favorite }
            return first.modified > second.modified
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let initiative {
                Label(initiative, systemImage: "leaf.fill").font(.system(size: 23, weight: .semibold))
                    .padding(.horizontal, 18).padding(.bottom, 13)
                LinearTabs(labels: ["Overview", "Activity", "Projects"], selected: $overview)
            } else {
                LinearTabs(labels: ["Active", "All projects", "Completed"], selected: $selection)
            }
            if overview == "Activity" {
                List {
                    ForEach(projects) { item in
                        ForEach(item.updates) { update in ProjectUpdateRow(project: item, update: update, includeTitle: true) }
                    }
                }.listStyle(.plain)
            } else if overview == "Overview" {
                List {
                    LabeledContent("Projects", value: "\(projects.count)")
                    let active = projects.filter { $0.phase == .progress }
                    LabeledContent("In Progress", value: "\(active.count)")
                    ForEach(projects) { item in ProjectRow(item: item) }
                }.listStyle(.plain)
            } else if projects.isEmpty {
                ContentUnavailableView("No projects", systemImage: "cube")
            } else {
                List {
                    ForEach([ProjectPhase.progress, .planned, .paused, .completed, .cancelled]) { phase in
                        let entries = projects.filter { $0.phase == phase }
                        if !entries.isEmpty {
                            Section(phase.rawValue) {
                                ForEach(entries) { item in ProjectRow(item: item) }
                            }
                        }
                    }
                }.listStyle(.plain)
            }
        }
        .toolbar {
            if initiative == nil {
                ToolbarItem(placement: .topBarLeading) {
                    LinearTitle(title: "Projects").frame(width: 180, alignment: .leading)
                }.sharedBackgroundVisibility(.hidden)
            }
            ToolbarItemGroup(placement: .topBarTrailing) {
                Button {
                    desk.modal = .project(LinearProject(team: team ?? book.primaryTeam, initiative: initiative))
                } label: { Image(systemName: "plus") }.accessibilityLabel("New project").accessibilityIdentifier("project.new")
                Menu {
                    Toggle("Sort by name", isOn: $alphabetical)
                    Button("New initiative", systemImage: "scope") { desk.modal = .newInitiative }
                    Button("Archive", systemImage: "archivebox") { desk.show(.archive) }
                } label: { Image(systemName: "ellipsis") }.accessibilityLabel("Project Options")
            }
        }
    }
}

struct ProjectRow: View {
    @EnvironmentObject private var desk: LinearDesk
    var item: LinearProject
    var body: some View {
        Button { desk.show(.project(item.id)) } label: {
            HStack(spacing: 11) {
                Image(systemName: item.icon).frame(width: 23)
                    .foregroundStyle(item.icon == "lightbulb.fill" ? LinearColor.active : Color.teal)
                VStack(alignment: .leading, spacing: 5) {
                    Text(item.title).font(.system(size: 16, weight: .medium)).lineLimit(2)
                    let progress = desk.workspace.progress(item.id)
                    HStack {
                        Text(item.code).font(.caption).foregroundStyle(.secondary)
                        if progress.total > 0 {
                            ProgressView(value: progress.fraction).tint(LinearColor.violet).frame(width: 56)
                            Text(progress.fraction, format: .percent.precision(.fractionLength(0)))
                                .font(.caption).foregroundStyle(.secondary)
                        }
                    }
                }
                Spacer()
                if let update = item.updates.first { Image(systemName: update.health.icon).foregroundStyle(update.health.color) }
                TeamAvatar(person: desk.workspace.member(item.lead), size: 23)
            }
            .frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle()).padding(.vertical, 6)
        }.buttonStyle(.plain).accessibilityIdentifier("project." + item.title)
            .contextMenu {
                Button("Edit project", systemImage: "pencil") { desk.modal = .project(item) }
                Button("Add issue", systemImage: "plus") { desk.newIssue(project: item.id) }
                Button(item.favorite ? "Remove favorite" : "Favorite project", systemImage: "star") {
                    desk.edit(item) { $0.favorite.toggle() }
                }
            }
    }
}

struct ProjectDetail: View {
    @EnvironmentObject private var desk: LinearDesk
    @Environment(\.dismiss) private var dismiss
    let id: UUID
    @State private var tab = "Overview"
    @State private var filter = IssueFilter()
    @State private var board = false
    @State private var deleting = false
    private var book: LinearWorkspace { desk.workspace }

    var body: some View {
        if let item = book.project(id) {
            VStack(alignment: .leading, spacing: 0) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(item.code).font(.caption2).foregroundStyle(.secondary)
                    HStack(spacing: 9) {
                        Image(systemName: item.icon).foregroundStyle(item.icon == "lightbulb.fill" ? LinearColor.active : Color.teal)
                        LinearTitle(title: item.title).accessibilityIdentifier("project.heading")
                    }
                }.padding(.horizontal, 19).padding(.top, 12).padding(.bottom, 11)
                LinearTabs(labels: ["Overview", "Updates", "Issues"], selected: $tab)
                switch tab {
                case "Issues":
                    if let active = item.milestones.first(where: { $0.id == filter.milestone }) {
                        Button(active.title, systemImage: "xmark.circle.fill") { filter.milestone = nil }
                            .font(.footnote).foregroundStyle(LinearColor.violet).padding(.horizontal, 17)
                    }
                    IssueCollection(scope: .project(id), filter: filter, board: board)
                case "Updates":
                    updates(item)
                default: overview(item)
                }
            }
            .toolbar {
                ToolbarItemGroup(placement: .topBarTrailing) {
                    Menu {
                        Button("New issue", systemImage: "circle.dashed") { desk.newIssue(project: id) }
                        Button("New milestone", systemImage: "diamond") { desk.modal = .milestone(id, nil) }
                        Button("New document", systemImage: "doc") { desk.modal = .document(id, nil) }
                        Button("Post update", systemImage: "square.and.pencil") { desk.modal = .update(id) }
                    } label: { Image(systemName: "plus") }.accessibilityLabel("Add").accessibilityIdentifier("project.add")
                    Menu {
                        Button(item.favorite ? "Remove favorite" : "Favorite project", systemImage: "star") {
                            desk.edit(item) { $0.favorite.toggle() }
                        }
                        Button(book.pinned.contains(id) ? "Remove pin" : "Pin to menu", systemImage: "pin") {
                            desk.change { workspace in
                                if workspace.pinned.contains(id) { workspace.pinned.removeAll { $0 == id } }
                                else { workspace.pinned.append(id) }
                            }
                        }
                        Button("Copy link", systemImage: "link") { UIPasteboard.general.string = desk.link(id, project: true) }
                        Button("Edit project", systemImage: "pencil") { desk.modal = .project(item) }
                        Button(board ? "List" : "Board", systemImage: "rectangle.split.3x1") { tab = "Issues"; board.toggle() }
                        Button("Delete project", systemImage: "trash", role: .destructive) { deleting = true }
                    } label: { Image(systemName: "ellipsis") }.accessibilityLabel("Project menu").accessibilityIdentifier("project.menu")
                }
            }
            .confirmationDialog("Archive this project? Its issues will be kept.", isPresented: $deleting, titleVisibility: .visible) {
                Button("Delete project", role: .destructive) {
                    if desk.change({ $0.archiveProject(id) }) { dismiss() }
                }
            }
        } else { ContentUnavailableView("Project unavailable", systemImage: "archivebox") }
    }

    private func overview(_ item: LinearProject) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 13) {
                if !item.summary.isEmpty { RichIssueText(value: item.summary) }
                HStack {
                    Text("Properties").font(.subheadline).foregroundStyle(.secondary)
                    Spacer()
                    Button { desk.modal = .project(item) } label: { Image(systemName: "ellipsis") }
                        .accessibilityLabel("Edit properties").accessibilityIdentifier("project.edit")
                }
                properties(item)
                let progress = book.progress(item.id)
                if progress.total > 0 {
                    Button { filter = .init(); tab = "Issues" } label: {
                        VStack(alignment: .leading, spacing: 7) {
                            HStack {
                                Text("Progress").font(.subheadline)
                                Spacer()
                                Text("\(progress.completed) of \(progress.total) issues").font(.caption)
                            }.foregroundStyle(.secondary)
                            ProgressView(value: progress.fraction).tint(LinearColor.violet)
                        }
                    }.buttonStyle(.plain).padding(.vertical, 6)
                }
                if let initiative = item.initiative {
                    Text("Initiatives").font(.subheadline).foregroundStyle(.secondary).padding(.top, 7)
                    Button { desk.show(.initiative(initiative)) } label: {
                        CapsuleTag { Image(systemName: "scope").foregroundStyle(.pink); Text(initiative); Image(systemName: "chevron.right") }
                    }
                }
                section("Resources") { desk.modal = .document(id, nil) }
                TagLayout {
                    ForEach(item.documents) { doc in
                        Button { desk.show(.document(id, doc.id)) } label: {
                            CapsuleTag { Image(systemName: "doc.fill").foregroundStyle(.cyan); Text(doc.title) }
                        }.accessibilityIdentifier("document." + doc.title)
                    }
                }
                if !item.overview.isEmpty {
                    Text("Description").font(.subheadline).foregroundStyle(.secondary).padding(.top, 8)
                    RichIssueText(value: item.overview)
                }
                section("Milestones") { desk.modal = .milestone(id, nil) }
                ForEach(item.milestones) { milestone in
                    milestoneRow(milestone, project: item)
                }
            }.padding(.horizontal, 19).padding(.vertical, 17).frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func properties(_ item: LinearProject) -> some View {
        TagLayout {
            Menu {
                ForEach(ProjectPhase.allCases) { phase in Button(phase.rawValue) { desk.edit(item) { $0.phase = phase } } }
            } label: {
                CapsuleTag { IssueStateIcon(value: item.phase.status); Text(item.phase.rawValue) }
            }.accessibilityIdentifier("project.phase")
            Menu {
                ForEach(Priority.allCases) { value in Button(value.rawValue) { desk.edit(item) { $0.priority = value } } }
            } label: {
                CapsuleTag { PriorityBars(value: item.priority); Text(item.priority.rawValue) }
            }
            Menu {
                Button("Unassigned") { desk.edit(item) { $0.lead = nil } }
                ForEach(book.members) { person in Button(person.name) { desk.edit(item) { $0.lead = person.id } } }
            } label: {
                CapsuleTag { TeamAvatar(person: book.member(item.lead), size: 16); Text(book.member(item.lead)?.name ?? "Lead") }
            }
            if item.start != nil || item.target != nil {
                Button { desk.modal = .project(item) } label: {
                    CapsuleTag {
                        Image(systemName: "calendar")
                        if let start = item.start { Text(start, format: .dateTime.day().month(.abbreviated)) }
                        if let target = item.target {
                            Image(systemName: "arrow.right")
                            Text(target, format: .dateTime.day().month(.abbreviated).year())
                        }
                    }
                }
            }
            Button { desk.show(.team(item.team)) } label: {
                CapsuleTag { Label(item.team, systemImage: book.team(item.team)?.icon ?? "person.2") }
            }
        }.buttonStyle(.plain)
    }

    private func section(_ title: String, action: @escaping () -> Void) -> some View {
        HStack {
            Text(title).font(.subheadline).foregroundStyle(.secondary)
            Spacer()
            Button(action: action) { Image(systemName: "plus") }.accessibilityLabel("Add " + title)
        }.padding(.top, 8)
    }

    private func milestoneRow(_ milestone: Milestone, project: LinearProject) -> some View {
        let progress = book.progress(project.id, milestone: milestone.id)
        return HStack(spacing: 12) {
            Button {
                filter.milestone = milestone.id
                tab = "Issues"
            } label: {
                HStack {
                    Image(systemName: progress.fraction == 1 ? "diamond.fill" : "diamond")
                        .foregroundStyle(progress.fraction == 1 ? LinearColor.violet : LinearColor.active)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(milestone.title).font(.system(size: 16, weight: .medium))
                        if let target = milestone.target { Text(target, style: .date).font(.caption).foregroundStyle(.secondary) }
                    }
                    Spacer()
                    Text("\(progress.completed)/\(progress.total)").font(.caption).foregroundStyle(.secondary)
                }.contentShape(Rectangle())
            }.buttonStyle(.plain).accessibilityIdentifier("milestone." + milestone.title)
            Menu {
                Button("New issue") {
                    var issue = book.newIssue(project: id)
                    issue.milestone = milestone.id
                    desk.modal = .create(issue)
                }
                Button("Edit") { desk.modal = .milestone(id, milestone) }
                Button("Delete", role: .destructive) {
                    desk.edit(project) { $0.milestones.removeAll { $0.id == milestone.id } }
                    if filter.milestone == milestone.id { filter.milestone = nil }
                }
            } label: { Image(systemName: "ellipsis") }.accessibilityLabel("Milestone options")
        }.padding(.vertical, 5)
    }

    private func updates(_ item: LinearProject) -> some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 19) {
                ForEach(item.updates) { update in
                    ProjectUpdateRow(project: item, update: update)
                    Divider()
                }
                Button("Post update", systemImage: "square.and.pencil") { desk.modal = .update(id) }
                    .font(.subheadline).foregroundStyle(.secondary).accessibilityIdentifier("project.update")
            }.padding(19).frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

struct ProjectUpdateRow: View {
    @EnvironmentObject private var desk: LinearDesk
    var project: LinearProject
    var update: ProjectUpdate
    var includeTitle = false
    @State private var discussing = false

    var body: some View {
        let author = desk.workspace.member(update.author)
        VStack(alignment: .leading, spacing: 10) {
            if includeTitle {
                Button { desk.show(.project(project.id)) } label: {
                    Label(project.title, systemImage: project.icon).font(.headline)
                }
            }
            HStack(spacing: 6) {
                Label(update.health.rawValue, systemImage: update.health.icon)
                    .foregroundStyle(update.health.color)
                TeamAvatar(person: author, size: 18)
                Text(author?.name ?? update.author)
                Text("·")
                Text(update.created, style: .relative).lineLimit(1)
            }.font(.system(size: 13)).foregroundStyle(.secondary)
            RichIssueText(value: update.text)
            HStack(spacing: 10) {
                Button { discussing = true } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "bubble.left")
                        Text(update.commentDraft != nil ? "Draft" : update.comments.isEmpty
                             ? "Comment" : "\(update.comments.count) " + (update.comments.count == 1 ? "comment" : "comments"))
                    }
                    .padding(.horizontal, 9).frame(minHeight: 31)
                    .overlay(Capsule().stroke(LinearColor.fill))
                }
                .accessibilityIdentifier("project.comments." + project.code)
                UpdateReactions(project: project.id, update: update)
            }
            .buttonStyle(.plain).font(.system(size: 13)).foregroundStyle(.secondary)
        }
        .padding(.vertical, 5)
        .sheet(isPresented: $discussing) { ProjectDiscussion(project: project.id, update: update.id) }
    }
}

struct ProjectDocument: View {
    @EnvironmentObject private var desk: LinearDesk
    var project: UUID
    var id: UUID

    var body: some View {
        if let item = desk.workspace.project(project), let note = item.documents.first(where: { $0.id == id }) {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    LinearTitle(title: note.title)
                    Text(note.updated, style: .date).font(.caption).foregroundStyle(.secondary)
                    RichIssueText(value: note.body).textSelection(.enabled)
                }.padding(20).frame(maxWidth: .infinity, alignment: .leading)
            }
            .toolbar {
                Button("Edit") { desk.modal = .document(project, note) }
                ShareLink(item: note.body)
            }
        }
    }
}
