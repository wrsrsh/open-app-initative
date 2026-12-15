import SwiftUI

@main
struct OpenLinearApp: App {
    @StateObject private var desk = LinearDesk()

    var body: some Scene {
        WindowGroup {
            Group {
                if desk.onboarding { WorkspaceSetup() }
                else { LinearShell() }
            }
            .environmentObject(desk)
            .environment(\.locale, desk.workspace.regionalDates.map {
                Locale(identifier: $0 == "United States" ? "en_US" : "en_GB")
            } ?? .current)
            .preferredColorScheme(desk.scheme)
            .tint(LinearColor.violet)
            .onOpenURL(perform: desk.follow)
            .alert("OpenLinear", isPresented: Binding(get: { desk.error != nil }, set: { if !$0 { desk.error = nil } })) {
                Button("OK", role: .cancel) {}
            } message: { Text(desk.error ?? "") }
        }
    }
}

enum LinearRoute: Hashable {
    case issue(UUID), project(UUID), issues(String, IssueScope), view(UUID), team(String), member(String)
    case initiative(String), document(UUID, UUID), archive, settings, guide
}

enum LinearModal: Identifiable {
    case jump, search, customize, create(LinearIssue), project(LinearProject), update(UUID), milestone(UUID, Milestone?)
    case document(UUID, ProjectNote?), newTeam, newMember, newInitiative, theme
    var id: String {
        switch self {
        case .jump: "jump"
        case .search: "search"
        case .customize: "customize"
        case .create(let issue): "issue-\(issue.id)"
        case .project(let item): "project-\(item.id)"
        case .update: "update"
        case .milestone: "milestone"
        case .document: "document"
        case .newTeam: "team"
        case .newMember: "member"
        case .newInitiative: "initiative"
        case .theme: "theme"
        }
    }
}

@MainActor
final class LinearDesk: ObservableObject {
    @Published private(set) var workspace = LinearWorkspace.example()
    @Published var path: [LinearRoute] = []
    @Published var tab = LinearTab.inbox
    @Published var modal: LinearModal?
    @Published private var entry = WorkspaceEntry.workspace
    @Published private(set) var savedSetup: WorkspaceSetupDraft?
    var onboarding: Bool { entry != .workspace }
    @Published var error: String?
    private var disk: LinearDisk?
    private let sample: Bool

    var scheme: ColorScheme? {
        switch workspace.theme {
        case "Light": .light
        case "Dark": .dark
        default: nil
        }
    }

    init() {
        let args = ProcessInfo.processInfo.arguments
        let id = args.firstIndex(of: "--sample-library").flatMap { i in
            args.indices.contains(i + 1) ? UUID(uuidString: args[i + 1]) : nil
        }
        sample = id != nil
        do {
            let disk = try LinearDisk.library(id)
            if let value = try disk.read() { workspace = value }
            else if sample && !args.contains("--intro") {
                if args.contains("--dark") { workspace.theme = "Dark" }
                try disk.save(workspace)
            } else {
                entry = .setup
                do { savedSetup = try disk.readSetup() }
                catch { self.error = "The setup draft couldn’t be read. It was preserved. You can still create a new workspace." }
            }
            self.disk = disk
        } catch { self.error = "Couldn’t open this workspace. Its original file was preserved. " + error.localizedDescription }
    }

    @discardableResult
    func change(_ operation: (inout LinearWorkspace) -> Void) -> Bool {
        guard let disk else { error = "This workspace cannot be saved."; return false }
        var updated = workspace
        operation(&updated)
        do {
            try disk.save(updated)
            workspace = updated
            return true
        } catch { self.error = error.localizedDescription; return false }
    }

    func saveSetup(_ value: WorkspaceSetupDraft, replacing id: UUID?) throws {
        guard entry == .setup, let disk else { throw CocoaError(.fileWriteUnknown) }
        savedSetup = try disk.saveSetup(value, replacing: id)
    }

    func discardSetup(_ id: UUID) {
        guard entry == .setup, let disk else { return }
        do {
            try disk.discardSetup(id)
            savedSetup = nil
        } catch { self.error = "The saved setup couldn’t be removed. Reopen the app and try again." }
    }

    func acceptSetup(_ value: LinearWorkspace) throws {
        guard let disk else { throw CocoaError(.fileWriteUnknown) }
        if let saved = try entry.accept(value, on: disk) {
            workspace = saved
            savedSetup = nil
        }
    }

    // Close and an interactive sheet dismissal have the same meaning. Before
    // acceptance the welcome screen remains. After acceptance show Inbox.
    func finishSetup() {
        guard entry == .starter else { return }
        select(.inbox)
        entry.dismissSetup()
    }

    func select(_ tab: LinearTab) {
        modal = nil
        path = []
        self.tab = tab
    }

    func show(_ route: LinearRoute) {
        modal = nil
        switch route {
        case .issue(let id), .project(let id):
            change { $0.remember(id) }
        default: break
        }
        if path.last != route { path.append(route) }
    }

    func newIssue(team: String? = nil, project: UUID? = nil, parent: UUID? = nil,
                  status: Workflow = .todo, assign: Bool = false) {
        if status == .todo, let draft = workspace.draft(team: team, project: project, parent: parent) {
            modal = .create(draft)
            return
        }
        var issue = workspace.newIssue(team: team, project: project, parent: parent)
        issue.status = status
        if assign { issue.assignee = workspace.me }
        modal = .create(issue)
    }

    func storeIssue(_ item: LinearIssue) throws -> Bool {
        guard let disk else { throw CocoaError(.fileWriteUnknown) }
        guard let updated = try disk.recording(item, in: workspace) else { return false }
        workspace = updated
        return true
    }

    @discardableResult
    func save(_ item: LinearIssue) -> Bool {
        do {
            guard try storeIssue(item) else {
                error = "Check the issue title, team and parent."
                return false
            }
            return true
        } catch {
            self.error = error.localizedDescription
            return false
        }
    }

    @discardableResult
    func save(_ item: LinearProject) -> Bool {
        var accepted = false
        guard change({ accepted = $0.save(item) }) else { return false }
        if !accepted { error = "Check the project name and dates." }
        return accepted
    }

    func edit(_ item: LinearIssue, change: (inout LinearIssue) -> Void) {
        guard var copy = workspace.issue(item.id) else { return }
        change(&copy)
        save(copy)
    }

    func edit(_ item: LinearProject, change: (inout LinearProject) -> Void) {
        guard var copy = workspace.project(item.id) else { return }
        change(&copy)
        save(copy)
    }

    func link(_ id: UUID, project: Bool = false) -> String {
        "openlinear://" + (project ? "project/" : "issue/") + id.uuidString
    }

    func follow(_ url: URL) {
        guard !onboarding, url.scheme == "openlinear", let id = UUID(uuidString: url.lastPathComponent) else { return }
        switch url.host {
        case "issue" where workspace.issue(id) != nil: show(.issue(id))
        case "project" where workspace.project(id) != nil: show(.project(id))
        default: error = "This link doesn’t point to an item in your local workspace."
        }
    }
}

struct LinearShell: View {
    @EnvironmentObject private var desk: LinearDesk
    private var book: LinearWorkspace { desk.workspace }

    var body: some View {
        NavigationStack(path: $desk.path) {
            root
                .navigationBarTitleDisplayMode(.inline)
                .navigationDestination(for: LinearRoute.self) { route in
                    destination(route).navigationBarTitleDisplayMode(.inline)
                }
        }
        .tint(.primary)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if showNavigation { bar }
        }
        .background {
            CommandGesture { if desk.modal == nil { desk.modal = .search } }.allowsHitTesting(false)
        }
        .sheet(item: $desk.modal) { value in
            sheet(value).environmentObject(desk)
        }
    }

    private var showNavigation: Bool {
        if case .issue = desk.path.last { return false }
        return true
    }

    @ViewBuilder private var root: some View {
        switch desk.tab {
        case .inbox: LinearInbox()
        case .mine: IssuesPane(title: "My issues", scope: .mine, personal: true)
        case .projects: ProjectDirectory()
        case .favorites, .views, .teams, .initiatives, .pulse: WorkspaceDirectory(tab: desk.tab)
        }
    }

    @ViewBuilder private func destination(_ route: LinearRoute) -> some View {
        switch route {
        case .issue(let id): IssueDetail(id: id)
        case .project(let id): ProjectDetail(id: id)
        case .issues(let title, let scope): IssuesPane(title: title, scope: scope)
        case .view(let id):
            if let saved = book.savedViews.first(where: { $0.id == id }) {
                IssuesPane(title: saved.title, scope: saved.scope, view: saved).id(saved.id)
            } else { ContentUnavailableView("View unavailable", systemImage: "line.3.horizontal.decrease") }
        case .team(let key): TeamPage(key: key)
        case .member(let key): IssuesPane(title: book.member(key)?.name ?? "Member", scope: .person(key))
        case .initiative(let title): ProjectDirectory(initiative: title)
        case .document(let project, let document): ProjectDocument(project: project, id: document)
        case .settings: WorkspaceSettings()
        case .guide: WorkspaceGuideView()
        case .archive: ArchivePane()
        }
    }

    @ViewBuilder private func sheet(_ value: LinearModal) -> some View {
        switch value {
        case .jump: JumpPanel()
        case .customize: CustomizePanel()
        case .search: LinearSearch()
        case .create(let item): IssueComposer(draft: item)
        case .project(let item): ProjectComposer(draft: item)
        case .milestone, .update, .document, .newTeam, .newMember, .newInitiative, .theme:
            WorkspaceEditor(action: value)
        }
    }

    private var bar: some View {
        HStack(spacing: 12) {
            HStack(spacing: 2) {
                ForEach(Array(book.navigation.prefix(3))) { tab in
                    Button { desk.select(tab) } label: {
                        Image(systemName: tab.icon)
                            .frame(maxWidth: .infinity, minHeight: 46)
                            .background(desk.tab == tab && desk.path.isEmpty ? LinearColor.fill : .clear, in: Capsule())
                    }
                    .accessibilityLabel(tab.rawValue).accessibilityIdentifier("tab." + tab.rawValue)
                }
                Button { desk.modal = .jump } label: {
                    HStack(spacing: 4) {
                        if !book.navigation.prefix(3).contains(desk.tab) { Image(systemName: desk.tab.icon) }
                        Image(systemName: "chevron.up.chevron.down").font(.system(size: 14, weight: .semibold))
                    }.frame(maxWidth: .infinity, minHeight: 46)
                        .background(!book.navigation.prefix(3).contains(desk.tab) ? LinearColor.fill : .clear, in: Capsule())
                }
                .accessibilityLabel("Workspace Menu").accessibilityIdentifier("linear.jump")
            }
            .padding(4).glassEffect(.regular, in: Capsule())
            Button { desk.modal = .search } label: {
                Image(systemName: "magnifyingglass").frame(width: 53, height: 53)
            }.glassEffect(.regular, in: Circle())
                .keyboardShortcut("k", modifiers: .command)
                .accessibilityLabel("Search").accessibilityIdentifier("linear.search")
        }
        .buttonStyle(.plain).font(.system(size: 19, weight: .medium))
        .padding(.horizontal, 22).padding(.bottom, 7)
    }
}

enum LinearColor {
    static let violet = Color(red: 0.37, green: 0.42, blue: 0.84)
    static let fill = Color(uiColor: UIColor.tertiarySystemFill)
    static let surface = Color(uiColor: .secondarySystemBackground)
    static let muted = Color(uiColor: .secondaryLabel)
    static let separator = Color(uiColor: .separator).opacity(0.5)
    static let active = Color(red: 0.94, green: 0.72, blue: 0.23)
    static func label(_ name: String) -> Color {
        switch name {
        case "Bug": .red
        case "Feature": .purple
        case "Improvement": .blue
        case "Design": .pink
        case "iOS": .indigo
        default: .green
        }
    }
}

extension LinearTab {
    var icon: String {
        switch self {
        case .inbox: "tray.fill"
        case .mine: "viewfinder.circle"
        case .favorites: "star"
        case .projects: "cube"
        case .views: "square.3.layers.3d"
        case .teams: "person.crop.square"
        case .initiatives: "scope"
        case .pulse: "waveform.path.ecg"
        }
    }
}

extension Workflow {
    var color: Color {
        switch self {
        case .triage: .orange
        case .doing: LinearColor.active
        case .review: .green
        case .done: LinearColor.violet
        case .todo, .backlog, .cancelled: .secondary
        }
    }
    var icon: String {
        switch self {
        case .triage: "tray.circle"
        case .backlog: "circle.dashed"
        case .todo: "circle"
        case .doing: "circle.lefthalf.filled"
        case .review: "circle.bottomhalf.filled"
        case .done: "checkmark.circle.fill"
        case .cancelled: "xmark.circle.fill"
        }
    }
}

extension ProjectPhase {
    var status: Workflow {
        switch self {
        case .planned: .todo
        case .progress: .doing
        case .paused: .backlog
        case .completed: .done
        case .cancelled: .cancelled
        }
    }
}

extension Health {
    var color: Color {
        switch self {
        case .onTrack: .green
        case .risk: .orange
        case .offTrack: .red
        }
    }
    var icon: String {
        switch self {
        case .onTrack: "arrow.up.right.circle.fill"
        case .risk: "arrow.right.circle.fill"
        case .offTrack: "arrow.down.right.circle.fill"
        }
    }
}

struct IssueStateIcon: View {
    var value: Workflow
    var body: some View { Image(systemName: value.icon).foregroundStyle(value.color).accessibilityLabel(value.rawValue) }
}

struct PriorityBars: View {
    var value: Priority
    var body: some View {
        Group {
            if value == .urgent {
                Image(systemName: "exclamationmark.square.fill").foregroundStyle(.orange)
            } else if value == .none {
                Image(systemName: "ellipsis").foregroundStyle(.secondary)
            } else {
                HStack(alignment: .bottom, spacing: 1.6) {
                    ForEach(0..<3, id: \.self) { i in
                        RoundedRectangle(cornerRadius: 0.8)
                            .fill(i < (4 - value.rank) ? Color.secondary : Color.secondary.opacity(0.25))
                            .frame(width: 3, height: CGFloat(5 + i * 3))
                    }
                }
            }
        }.frame(width: 16).accessibilityLabel(value.rawValue)
    }
}

struct TeamAvatar: View {
    let person: Person?
    var size: CGFloat = 25
    var body: some View {
        if let person {
            Text(person.initials).font(.system(size: size * 0.41, weight: .semibold))
                .foregroundStyle(.white).frame(width: size, height: size)
                .background(Color(hue: person.hue, saturation: 0.60, brightness: 0.74).gradient, in: Circle())
                .accessibilityLabel(person.name)
        } else {
            Image(systemName: "person.crop.circle.dashed").font(.system(size: size - 3))
                .frame(width: size, height: size).foregroundStyle(.tertiary).accessibilityLabel("Unassigned")
        }
    }
}

struct CapsuleTag<Content: View>: View {
    @ViewBuilder var content: () -> Content
    var body: some View {
        HStack(spacing: 5) { content() }.font(.system(size: 13, weight: .medium))
            .lineLimit(1).foregroundStyle(.primary)
            .padding(.horizontal, 10).frame(height: 30)
            .background(LinearColor.fill, in: Capsule())
    }
}

struct LinearTabs: View {
    var labels: [String]
    @Binding var selected: String
    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 4) {
                ForEach(labels, id: \.self) { label in
                    Button { selected = label } label: {
                        Text(label).font(.system(size: 14, weight: .medium))
                            .foregroundStyle(label == selected ? Color.primary : Color.secondary)
                            .padding(.horizontal, 13).frame(height: 34)
                            .background(selected == label ? LinearColor.fill : .clear, in: Capsule())
                    }.buttonStyle(.plain).accessibilityIdentifier("segment." + label)
                }
            }.padding(.horizontal, 17).padding(.vertical, 7)
        }
    }
}

struct LinearTitle: View {
    var title: String
    var body: some View {
        Text(title).font(.system(size: 24, weight: .semibold)).tracking(-0.4)
            .lineLimit(1).minimumScaleFactor(0.7).accessibilityAddTraits(.isHeader)
    }
}
