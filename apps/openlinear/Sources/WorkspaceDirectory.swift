import SwiftUI

struct WorkspaceDirectory: View {
    @EnvironmentObject private var desk: LinearDesk
    let tab: LinearTab
    private var book: LinearWorkspace { desk.workspace }

    var body: some View {
        List {
            switch tab {
            case .favorites:
                let projects = book.activeProjects.filter(\.favorite)
                let issues = book.activeIssues.filter(\.favorite)
                let views = book.savedViews.filter(\.pinned)
                if projects.isEmpty && issues.isEmpty && views.isEmpty { ContentUnavailableView("No favorites", systemImage: "star") }
                if !views.isEmpty {
                    Section("Saved views") { ForEach(views) { item in SavedViewRow(view: item) } }
                }
                if !projects.isEmpty { Section("Projects") { ForEach(projects) { item in ProjectRow(item: item) } } }
                if !issues.isEmpty { Section("Issues") { ForEach(issues) { item in IssueRow(item: item) } } }
            case .teams:
                ForEach(book.teams) { team in
                    Button { desk.show(.team(team.id)) } label: {
                        HStack(spacing: 10) {
                            Image(systemName: team.icon).frame(width: 24).foregroundStyle(LinearColor.violet)
                            Text(team.name).font(.body.weight(.medium))
                            Spacer()
                            Text(team.id).font(.caption).foregroundStyle(.secondary)
                        }.frame(height: 37).contentShape(Rectangle())
                    }.buttonStyle(.plain).accessibilityIdentifier("team." + team.id)
                }
                Section("Members") {
                    ForEach(book.members) { person in
                        Button { desk.show(.member(person.id)) } label: {
                            HStack {
                                TeamAvatar(person: person)
                                Text(person.name)
                                if person.id == book.me { Text("(you)").foregroundStyle(.secondary) }
                            }
                        }.buttonStyle(.plain)
                    }
                }
            case .views:
                if !book.savedViews.isEmpty {
                    Section("Saved views") { ForEach(book.savedViews) { item in SavedViewRow(view: item) } }
                }
                Section("Issues") {
                    issueLink("All issues", "circle.dashed", .all)
                    issueLink("Active", "circle.lefthalf.filled", .active)
                    issueLink("Triage", "tray", .triage)
                    issueLink("Backlog", "tray.full", .backlog)
                    issueLink("Recent activity", "clock", .recent)
                }
                Section("Cycles") {
                    ForEach((book.cycle - 1)...(book.cycle + 2), id: \.self) { index in
                        issueLink("Cycle \(index)", "arrow.triangle.2.circlepath", .cycle(index))
                    }
                }
                Section("Labels") {
                    ForEach(book.labels, id: \.self) { item in issueLink(item, "tag", .label(item)) }
                }
            case .initiatives:
                ForEach(book.initiatives, id: \.self) { initiative in
                    Button { desk.show(.initiative(initiative)) } label: {
                        HStack {
                            Image(systemName: "scope").foregroundStyle(.pink)
                            Text(initiative)
                            Spacer()
                            Text("\(book.activeProjects.filter { $0.initiative == initiative }.count)")
                                .font(.footnote).foregroundStyle(.secondary)
                        }.frame(height: 39).contentShape(Rectangle())
                    }.buttonStyle(.plain).accessibilityIdentifier("initiative." + initiative)
                }
            case .pulse:
                ForEach(book.activeProjects.sorted { $0.modified > $1.modified }) { item in
                    ForEach(item.updates) { update in ProjectUpdateRow(project: item, update: update, includeTitle: true) }
                }
                if book.activeProjects.allSatisfy(\.updates.isEmpty) {
                    ContentUnavailableView("No project updates", systemImage: "waveform.path.ecg")
                }
            default: EmptyView()
            }
        }.listStyle(.plain)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                LinearTitle(title: tab.rawValue).frame(width: 180, alignment: .leading)
            }.sharedBackgroundVisibility(.hidden)
            ToolbarItem(placement: .topBarTrailing) {
                if tab == .teams {
                    Menu {
                        Button("New team", systemImage: "person.2") { desk.modal = .newTeam }
                        Button("Add teammate", systemImage: "person.badge.plus") { desk.modal = .newMember }
                    } label: { Image(systemName: "plus") }
                } else if tab == .initiatives {
                    Button { desk.modal = .newInitiative } label: { Image(systemName: "plus") }.accessibilityLabel("New initiative")
                } else {
                    Button { desk.newIssue() } label: { Image(systemName: "square.and.pencil") }.accessibilityLabel("New issue")
                }
            }
        }
    }

    private func issueLink(_ title: String, _ icon: String, _ scope: IssueScope) -> some View {
        Button { desk.show(.issues(title, scope)) } label: {
            HStack {
                Image(systemName: icon).frame(width: 22).foregroundStyle(.secondary)
                Text(title)
                Spacer()
                Text(String(book.visible(scope).count)).font(.footnote).foregroundStyle(.secondary)
            }.frame(height: 32).contentShape(Rectangle())
        }.buttonStyle(.plain).accessibilityIdentifier("view." + title)
    }
}

struct TeamPage: View {
    @EnvironmentObject private var desk: LinearDesk
    let key: String
    @State private var tab = "Active"

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            LinearTabs(labels: ["Active", "All issues", "Backlog", "Triage", "Projects"], selected: $tab)
            if tab == "Projects" {
                List {
                    ForEach(desk.workspace.activeProjects.filter { $0.team == key }) { project in ProjectRow(item: project) }
                    Button("Create project", systemImage: "plus") { desk.modal = .project(LinearProject(team: key)) }
                }.listStyle(.plain)
            } else {
                IssueCollection(scope: scope, filter: IssueFilter(team: key))
            }
        }
        .navigationTitle(desk.workspace.team(key)?.name ?? key)
        .toolbar {
            Button {
                desk.newIssue(team: key, status: tab == "Backlog" ? .backlog : tab == "Triage" ? .triage : .todo)
            } label: { Image(systemName: "plus") }.accessibilityLabel("New issue")
        }
    }

    private var scope: IssueScope {
        switch tab {
        case "Active": .active
        case "Backlog": .backlog
        case "Triage": .triage
        default: .all
        }
    }
}

struct WorkspaceSettings: View {
    @EnvironmentObject private var desk: LinearDesk
    private var book: LinearWorkspace { desk.workspace }

    var body: some View {
        Form {
            Section {
                HStack {
                    TeamAvatar(person: book.member(book.me), size: 40)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(book.member(book.me)?.name ?? "You").font(.headline)
                        Text(book.name).foregroundStyle(.secondary)
                    }
                }
                if let progress = book.starterProgress {
                    Button {
                        desk.show(.guide)
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: "list.bullet.rectangle").foregroundStyle(LinearColor.violet)
                            VStack(alignment: .leading, spacing: 4) {
                                Text("Workspace guide").font(.body.weight(.medium))
                                Text("\(progress.completed) of \(progress.rows.count) done · Pull request lesson")
                                    .font(.footnote).foregroundStyle(.secondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            Spacer(minLength: 0)
                            Image(systemName: "chevron.right").font(.footnote).foregroundStyle(.tertiary)
                        }.padding(.vertical, 4)
                    }
                    .accessibilityIdentifier("settings.guide")
                }
            } footer: { Text("This workspace and all its activity are stored only on this device.") }
            Section("Preferences") {
                Picker("Appearance", selection: Binding(get: { book.theme }, set: { value in desk.change { $0.theme = value } })) {
                    ForEach(["System", "Light", "Dark"], id: \.self) { theme in Text(theme).tag(theme) }
                }
                Button("Customize navigation", systemImage: "slider.horizontal.3") { desk.modal = .customize }
                Button("Archive", systemImage: "archivebox") { desk.show(.archive) }
            }
            Section("Inbox") {
                Toggle("Issue assignments", isOn: Binding(get: { book.notifyAssigned },
                                                          set: { value in desk.change { $0.notifyAssigned = value } }))
                Toggle("Project updates", isOn: Binding(get: { book.notifyProjects },
                                                        set: { value in desk.change { $0.notifyProjects = value } }))
            }
            Section("Workspace") {
                Button("New team", systemImage: "person.2") { desk.modal = .newTeam }
                Button("Add teammate", systemImage: "person.badge.plus") { desk.modal = .newMember }
                Button("New initiative", systemImage: "scope") { desk.modal = .newInitiative }
                Stepper("Current cycle  \(book.cycle)", value: Binding(get: { book.cycle },
                    set: { value in desk.change { $0.cycle = value } }), in: 1...999)
            }
        }.navigationTitle("Settings")
    }
}

struct ArchivePane: View {
    @EnvironmentObject private var desk: LinearDesk
    var body: some View {
        List {
            let issues = desk.workspace.issues.filter { $0.deleted != nil }
            let projects = desk.workspace.projects.filter { $0.deleted != nil }
            let notifications = desk.workspace.inbox.filter(\.archived)
            if issues.isEmpty && projects.isEmpty && notifications.isEmpty {
                ContentUnavailableView("Archive is empty", systemImage: "archivebox")
            }
            if !issues.isEmpty {
                Section("Issues") { ForEach(issues) { item in row(item.code + "  " + item.title, id: item.id) } }
            }
            if !projects.isEmpty {
                Section("Projects") { ForEach(projects) { item in row(item.title, id: item.id) } }
            }
            if !notifications.isEmpty {
                Section("Inbox") {
                    ForEach(notifications) { entry in
                        HStack {
                            Text(entry.summary)
                            Spacer()
                            Button("Restore") { desk.change { $0.updateInbox(entry.id) { $0.archived = false } } }
                        }
                    }
                }
            }
        }.navigationTitle("Archive")
    }

    private func row(_ title: String, id: UUID) -> some View {
        HStack {
            Text(title)
            Spacer()
            Button("Restore") { desk.change { $0.restore(id) } }
        }
    }
}
