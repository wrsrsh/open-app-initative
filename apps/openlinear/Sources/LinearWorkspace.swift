import Foundation

enum Workflow: String, CaseIterable, Codable, Identifiable {
    case triage = "Triage", backlog = "Backlog", todo = "Todo", doing = "In Progress"
    case review = "In Review", done = "Done", cancelled = "Canceled"
    var id: String { rawValue }
    var closed: Bool { self == .done || self == .cancelled }
    var started: Bool { self == .doing || self == .review }
}

enum Priority: String, CaseIterable, Codable, Identifiable {
    case urgent = "Urgent", high = "High", medium = "Medium", low = "Low", none = "No priority"
    var id: String { rawValue }
    var rank: Int { Self.allCases.firstIndex(of: self) ?? 4 }
}

enum ProjectPhase: String, CaseIterable, Codable, Identifiable {
    case planned = "Planned", progress = "In Progress", paused = "Paused", completed = "Completed", cancelled = "Canceled"
    var id: String { rawValue }
}

enum Health: String, CaseIterable, Codable, Identifiable {
    case onTrack = "On track", risk = "At risk", offTrack = "Off track"
    var id: String { rawValue }
}

/// One preview and validation rule for the local setup form and the team
/// created when the user finishes the tour. Empty input follows the name.
struct WorkspaceIdentity: Equatable, Sendable {
    let name: String
    let suggested: String
    let issuePrefix: String?
    let custom: Bool
    var canCreate: Bool { !name.isEmpty && issuePrefix != nil }

    init(name: String, customPrefix: String) {
        self.name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let automatic = String(LinearWorkspace.identifier(self.name).prefix(3))
        suggested = automatic.isEmpty ? "APP" : automatic
        let input = customPrefix.trimmingCharacters(in: .whitespacesAndNewlines)
        custom = !input.isEmpty
        if !custom {
            issuePrefix = suggested
        } else if input.count <= 5 && input.allSatisfy({ $0.isASCII && ($0.isLetter || $0.isNumber) }) {
            issuePrefix = input.uppercased()
        } else {
            issuePrefix = nil
        }
    }
}

struct LocalTeam: Identifiable, Codable, Equatable {
    var id: String
    var name: String
    var icon: String
    var next = 1
    var projectNumber = 1
}

struct Person: Identifiable, Codable, Equatable {
    var id: String
    var name: String
    var hue: Double
    var initials: String { name.split(separator: " ").compactMap(\.first).prefix(2).map(String.init).joined() }
}

struct Milestone: Identifiable, Codable, Equatable {
    var id = UUID()
    var title: String
    var target: Date?
}

struct ProjectNote: Identifiable, Codable, Equatable {
    var id = UUID()
    var title: String
    var body: String
    var updated = Date()
}

struct ProjectUpdate: Identifiable, Codable, Equatable {
    var id = UUID()
    var author: String
    var health: Health
    var text: String
    var created = Date()
    var notes: [IssueEvent]?
    var commentDraft: String?
    var reactions: [String: Set<String>]?

    var comments: [IssueEvent] { notes ?? [] }
    var symbols: [String] { (reactions ?? [:]).keys.sorted() }

    enum Action {
        case draft(String), post(String), edit(UUID, String), remove(UUID), react(String)
    }

    fileprivate mutating func change(_ action: Action, as user: String, at time: Date) -> Bool {
        switch action {
        case .draft(let value):
            commentDraft = value.isEmpty ? nil : value
        case .post(let input):
            let body = input.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !body.isEmpty, commentDraft == input else { return false }
            var entries = comments
            entries.append(.init(author: user, text: body, comment: true, created: time))
            notes = entries
            commentDraft = nil
        case let .edit(id, input):
            let body = input.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !body.isEmpty, let index = comments.firstIndex(where: { $0.id == id && $0.author == user }) else {
                return false
            }
            notes?[index].text = body
            notes?[index].edited = time
        case .remove(let id):
            guard comments.contains(where: { $0.id == id && $0.author == user }) else { return false }
            notes?.removeAll { $0.id == id }
            if notes?.isEmpty == true { notes = nil }
        case .react(let symbol):
            guard !symbol.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return false }
            var counts = reactions ?? [:]
            var people = counts[symbol] ?? []
            if !people.insert(user).inserted { people.remove(user) }
            counts[symbol] = people.isEmpty ? nil : people
            reactions = counts.isEmpty ? nil : counts
        }
        return true
    }
}

struct LinearProject: Identifiable, Codable, Equatable {
    var id = UUID()
    var code = ""
    var title = ""
    var summary = ""
    var overview = ""
    var icon = "cube"
    var team: String
    var phase = ProjectPhase.planned
    var priority = Priority.none
    var lead: String?
    var start: Date?
    var target: Date?
    var initiative: String?
    var milestones: [Milestone] = []
    var documents: [ProjectNote] = []
    var updates: [ProjectUpdate] = []
    var favorite = false
    var deleted: Date?
    var modified = Date()
}

struct IssueEvent: Identifiable, Codable, Equatable {
    var id = UUID()
    var author: String
    var text: String
    var comment = false
    var replyTo: UUID?
    var reactions: [String: Set<String>] = [:]
    var edited: Date?
    var created = Date()
}

struct CommentDraft: Codable, Equatable {
    var text = ""
    var reply: UUID?
}

struct IssueRelation: Identifiable, Codable, Equatable {
    enum Kind: String, CaseIterable, Identifiable, Codable {
        case related = "Related", blocks = "Blocks", blocked = "Blocked by"
        var id: Self { self }
        var inverse: Self {
            switch self { case .related: .related; case .blocks: .blocked; case .blocked: .blocks }
        }
    }

    var id = UUID()
    let issue, target: UUID
    var kind: Kind

    func other(_ current: UUID) -> UUID? { current == issue ? target : current == target ? issue : nil }
    func label(from current: UUID) -> Kind { current == issue ? kind : kind.inverse }
    var dependency: (UUID, UUID)? {
        switch kind { case .blocks: (issue, target); case .blocked: (target, issue); case .related: nil }
    }
}

struct LinearIssue: Identifiable, Codable, Equatable {
    var id = UUID()
    var code = ""
    var title = ""
    var details = ""
    var team: String
    var status = Workflow.todo
    var priority = Priority.none
    var assignee: String?
    var creator: String
    var project: UUID?
    var milestone: UUID?
    var parent: UUID?
    var labels: [String] = []
    var points = 0
    var cycle: Int?
    var due: Date?
    var created = Date()
    var modified = Date()
    var deleted: Date?
    var favorite = false
    var subscribed = true
    var activity: [IssueEvent] = []
    var attachments: [Data] = []
    var comments: [IssueEvent] { activity.filter(\.comment) }

    func exactIdentifier(_ query: String) -> Bool {
        guard !code.isEmpty && !query.isEmpty else { return false }
        let plain = query.filter { !$0.isWhitespace && $0 != "-" }.uppercased()
        return code.replacingOccurrences(of: "-", with: "").uppercased() == plain
    }

    func matches(_ query: String) -> Bool {
        let query = query.trimmingCharacters(in: .whitespacesAndNewlines)
        if query.isEmpty || exactIdentifier(query) { return true }
        let parts = [title, details, code, team, status.rawValue, priority.rawValue] + labels + comments.map(\.text)
        return parts.contains { $0.localizedCaseInsensitiveContains(query) }
    }
}

struct InboxEntry: Identifiable, Codable, Equatable {
    var id = UUID()
    var issue: UUID?
    var project: UUID?
    var actor: String
    var summary: String
    var priority = false
    var read = false
    var snoozed: Date?
    var archived = false
    var created = Date()
    // Entries from the original reminder editor have no type marker.
    var reminder: Bool?
    var isReminder: Bool {
        reminder ?? (issue != nil && project == nil && priority && summary == "Reminder" && snoozed == created)
    }
}

enum ReminderPreset: String, CaseIterable, Identifiable {
    case hour = "In an hour", tomorrow = "Tomorrow morning", week = "In one week"
    var id: String { rawValue }

    func date(after now: Date, calendar: Calendar = .current) -> Date {
        switch self {
        case .hour: return now.addingTimeInterval(3600)
        case .tomorrow:
            let next = calendar.date(byAdding: .day, value: 1, to: now) ?? now.addingTimeInterval(86_400)
            return calendar.date(bySettingHour: 9, minute: 0, second: 0, of: next) ?? next
        case .week:
            return calendar.date(byAdding: .weekOfYear, value: 1, to: now) ?? now.addingTimeInterval(604_800)
        }
    }
}

enum IssueScope: Hashable, Codable {
    case mine, created, subscribed, recent, all, triage, active, backlog
    case project(UUID), team(String), cycle(Int), label(String), person(String), children(UUID)
}

enum StarterTab: String, CaseIterable, Identifiable {
    case all = "All issues", active = "Active", backlog = "Backlog"

    var id: String { rawValue }
    var scope: IssueScope {
        switch self {
        case .all: .all
        case .active: .active
        case .backlog: .backlog
        }
    }

    init(showing status: Workflow) {
        if status == .backlog { self = .backlog }
        else if status == .todo || status.started { self = .active }
        else { self = .all }
    }
}

// The first issue list uses the same filters as the main workspace. Preserve
// the user's ordering and assignment choice whenever the destination permits.
struct StarterIssueFilter: Equatable {
    var tab = StarterTab.active
    var onlyMine = false
    var sortByPriority = false

    func items(in workspace: LinearWorkspace) -> [LinearIssue] {
        let filter = IssueFilter(assignee: onlyMine ? workspace.me : nil)
        let items = workspace.visible(tab.scope, filter: filter)
        if sortByPriority { return items }
        return items.sorted {
            if $0.created == $1.created { return $0.code.localizedStandardCompare($1.code) == .orderedAscending }
            return $0.created < $1.created
        }
    }

    func draft(in workspace: LinearWorkspace) -> LinearIssue {
        var item = workspace.newIssue()
        if tab == .backlog { item.status = .backlog }
        if onlyMine { item.assignee = workspace.me }
        return item
    }

    func revealing(_ item: LinearIssue, in workspace: LinearWorkspace) -> Self {
        var result = self
        if tab != .all { result.tab = StarterTab(showing: item.status) }
        if item.assignee != workspace.me { result.onlyMine = false }
        return result
    }
}

struct IssueFilter: Equatable, Codable {
    var query = ""
    var states: Set<Workflow> = []
    var priorities: Set<Priority> = []
    var team: String?
    var project: UUID?
    var milestone: UUID?
    var label: String?
    var assignee: String?
    var openOnly = false

    func matches(_ item: LinearIssue) -> Bool {
        guard states.isEmpty || states.contains(item.status),
              priorities.isEmpty || priorities.contains(item.priority),
              team == nil || item.team == team, project == nil || item.project == project,
              milestone == nil || item.milestone == milestone,
              label.map(item.labels.contains) ?? true, assignee == nil || item.assignee == assignee,
              !openOnly || !item.status.closed else { return false }
        return item.matches(query)
    }
}

struct SavedIssueView: Identifiable, Codable, Equatable {
    var id = UUID()
    var title = ""
    var scope: IssueScope
    var filter: IssueFilter
    var board = false
    var grouped = true
    var pinned = false
}

enum LinearTab: String, CaseIterable, Codable, Identifiable {
    case inbox = "Inbox", mine = "My issues", favorites = "Favorites", projects = "Projects"
    case views = "Views", teams = "Teams", initiatives = "Initiatives", pulse = "Pulse"
    var id: String { rawValue }
}

struct ProjectProgress: Equatable {
    var completed: Int
    var total: Int
    var fraction: Double { total == 0 ? 0 : Double(completed) / Double(total) }
}

struct LinearWorkspace: Codable, Equatable {
    var name: String
    var me = "me"
    var members: [Person] = [.init(id: "me", name: "Alex", hue: 0.56)]
    var teams: [LocalTeam]
    var projects: [LinearProject] = []
    var issues: [LinearIssue] = []
    var inbox: [InboxEntry] = []
    var labels = ["Bug", "Feature", "Improvement", "Design", "iOS", "Android"]
    var initiatives: [String] = []
    var navigation = LinearTab.allCases
    var pinned: [UUID] = []
    var recent: [UUID] = []
    var theme = "System"
    var regionalDates: String?
    var notifyAssigned = true
    var notifyProjects = true
    var cycle = 14
    var issueDraft: LinearIssue?
    private(set) var otherDrafts: [LinearIssue]?
    var commentDrafts: [UUID: CommentDraft]?
    var relations: [IssueRelation]?
    var viewRecords: [SavedIssueView]?
    var savedViews: [SavedIssueView] { viewRecords ?? [] }

    /// Older workspaces only have issueDraft. Keep the latest draft there,
    /// and retain any other unsubmitted drafts behind it in recency order.
    var issueDrafts: [LinearIssue] {
        var occupied = Set(issues.map(\.id))
        return ([issueDraft].compactMap { $0 } + (otherDrafts ?? [])).filter {
            $0.code.isEmpty && $0.deleted == nil && team($0.team) != nil && occupied.insert($0.id).inserted
        }
    }

    func draft(team: String? = nil, project: UUID? = nil, parent: UUID? = nil) -> LinearIssue? {
        let requiredTeam = team ?? self.project(project)?.team ?? issue(parent)?.team
        return issueDrafts.first { item in
            (requiredTeam == nil || item.team == requiredTeam) &&
            (project == nil || item.project == project) &&
            (parent == nil || item.parent == parent)
        }
    }

    @discardableResult
    mutating func storeDraft(_ value: LinearIssue, now: Date = Date()) -> Bool {
        guard value.code.isEmpty, value.deleted == nil, team(value.team) != nil,
              !issues.contains(where: { $0.id == value.id }) else { return false }
        var item = value
        item.modified = now
        let rest = issueDrafts.filter { $0.id != value.id }
        issueDraft = item
        otherDrafts = rest.isEmpty ? nil : rest
        return true
    }

    mutating func discardDraft(_ id: UUID) {
        let rest = issueDrafts.filter { $0.id != id }
        issueDraft = rest.first
        otherDrafts = rest.count > 1 ? Array(rest.dropFirst()) : nil
    }

    mutating func placeTab(_ tab: LinearTab, at index: Int) {
        var seen: Set<LinearTab> = [tab]
        var order = (navigation + LinearTab.allCases).filter { seen.insert($0).inserted }
        order.insert(tab, at: max(0, min(index, order.count)))
        navigation = order
    }

    @discardableResult
    mutating func saveView(_ draft: SavedIssueView) -> Bool {
        var item = draft
        item.title = item.title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !item.title.isEmpty, !savedViews.contains(where: {
            $0.id != item.id && $0.title.localizedCaseInsensitiveCompare(item.title) == .orderedSame
        }) else { return false }
        var all = savedViews
        if let index = all.firstIndex(where: { $0.id == item.id }) { all[index] = item }
        else { all.append(item) }
        viewRecords = all
        return true
    }

    mutating func removeView(_ id: UUID) {
        viewRecords?.removeAll { $0.id == id }
    }

    var activeProjects: [LinearProject] { projects.filter { $0.deleted == nil } }
    var activeIssues: [LinearIssue] { issues.filter { $0.deleted == nil } }
    var primaryTeam: String { teams.first?.id ?? "APP" }

    func project(_ id: UUID?) -> LinearProject? { activeProjects.first { $0.id == id } }
    func issue(_ id: UUID?) -> LinearIssue? { activeIssues.first { $0.id == id } }
    func member(_ id: String?) -> Person? { members.first { $0.id == id } }

    func update(_ id: UUID, in parent: UUID) -> ProjectUpdate? {
        project(parent)?.updates.first { $0.id == id }
    }

    @discardableResult
    mutating func changeUpdate(_ id: UUID, in parent: UUID, _ action: ProjectUpdate.Action, now: Date = Date()) -> Bool {
        guard let p = projects.firstIndex(where: { $0.id == parent && $0.deleted == nil }),
              let u = projects[p].updates.firstIndex(where: { $0.id == id }) else { return false }
        let author = me
        return projects[p].updates[u].change(action, as: author, at: now)
    }
    func team(_ key: String) -> LocalTeam? { teams.first { $0.id == key } }

    func progress(_ project: UUID, milestone: UUID? = nil) -> ProjectProgress {
        let items = activeIssues.filter { $0.project == project && $0.status != .cancelled &&
            (milestone == nil || $0.milestone == milestone) }
        return .init(completed: items.filter { $0.status == .done }.count, total: items.count)
    }

    func visible(_ scope: IssueScope, filter: IssueFilter = .init()) -> [LinearIssue] {
        let values = activeIssues.filter { issue in
            guard filter.matches(issue) else { return false }
            switch scope {
            case .all, .recent: return true
            case .mine: return issue.assignee == me
            case .created: return issue.creator == me
            case .subscribed: return issue.subscribed
            case .triage: return issue.status == .triage
            case .backlog: return issue.status == .backlog
            case .active: return issue.status == .todo || issue.status.started
            case .team(let code): return issue.team == code
            case .project(let id): return issue.project == id
            case .cycle(let index): return issue.cycle == index
            case .label(let name): return issue.labels.contains(name)
            case .person(let id): return issue.assignee == id
            case .children(let id): return issue.parent == id
            }
        }
        return values.sorted {
            let first = $0.exactIdentifier(filter.query)
            if first != $1.exactIdentifier(filter.query) { return first }
            if scope == .recent { return $0.modified > $1.modified }
            if scope == .created { return $0.created > $1.created }
            if $0.status.closed != $1.status.closed { return !$0.status.closed }
            if $0.priority != $1.priority { return $0.priority.rank < $1.priority.rank }
            return $0.modified > $1.modified
        }
    }

    func notifications(at now: Date = Date(), snoozed: Bool = false) -> [InboxEntry] {
        inbox.filter { entry in
            guard !entry.archived, ((entry.snoozed ?? .distantPast) > now) == snoozed else { return false }
            return issue(entry.issue) != nil || project(entry.project) != nil
        }.sorted { $0.created > $1.created }
    }

    func newIssue(team: String? = nil, project id: UUID? = nil, parent: UUID? = nil) -> LinearIssue {
        let source = issue(parent)
        let projectID = id ?? source?.project
        let key = team ?? source?.team ?? project(projectID)?.team ?? primaryTeam
        return LinearIssue(team: key, creator: me, project: projectID, milestone: source?.milestone, parent: parent)
    }

    @discardableResult
    mutating func save(_ draft: LinearIssue, now: Date = Date()) -> Bool {
        var item = draft
        item.title = draft.title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !item.title.isEmpty, let team = teams.firstIndex(where: { $0.id == item.team }) else { return false }
        if let parent = item.parent {
            var ancestor: UUID? = parent
            var seen = Set([item.id])
            while let value = ancestor {
                guard let current = issue(value), seen.insert(value).inserted else { return false }
                ancestor = current.parent
            }
        }
        if let id = item.project, project(id)?.team != item.team { item.project = nil }
        if project(item.project)?.milestones.contains(where: { $0.id == item.milestone }) != true {
            item.milestone = nil
        }
        if item.assignee != nil && member(item.assignee) == nil { item.assignee = nil }
        let previous = issues.first { $0.id == item.id }
        // An empty code identifies a creation request. A duplicate tap or a
        // suspended composer can never reassign an already allocated code.
        if let previous {
            guard previous.deleted == nil, !item.code.isEmpty, previous.code == item.code else { return false }
        }
        if previous?.team != item.team {
            let occupied = Set(issues.map(\.code))
            repeat {
                item.code = "\(item.team)-\(teams[team].next)"
                teams[team].next += 1
            } while occupied.contains(item.code)
        }
        item.modified = now
        for label in item.labels where !labels.contains(label) { labels.append(label) }
        if let old = previous, let index = issues.firstIndex(where: { $0.id == item.id }) {
            var lines: [String] = []
            if old.title != item.title { lines.append("renamed “\(old.title)” to “\(item.title)”") }
            if old.status != item.status { lines.append("moved from \(old.status.rawValue) to \(item.status.rawValue)") }
            if old.priority != item.priority { lines.append("set priority to \(item.priority.rawValue)") }
            if old.assignee != item.assignee {
                lines.append(item.assignee.flatMap { member($0)?.name }.map { "assigned this issue to " + $0 } ?? "removed the assignee")
            }
            if old.team != item.team { lines.append("moved \(old.code) to \(item.team)") }
            if old.project != item.project {
                lines.append(project(item.project).map { "moved this issue to " + $0.title } ?? "removed the project")
            }
            if old.milestone != item.milestone { lines.append("updated the milestone") }
            if old.details != item.details { lines.append("edited the description") }
            if old.labels != item.labels { lines.append("changed the labels") }
            if old.due != item.due { lines.append("changed the due date") }
            if old.cycle != item.cycle { lines.append("changed the cycle") }
            if old.points != item.points { lines.append("updated the estimate") }
            item.activity += lines.map { .init(author: me, text: $0, created: now) }
            issues[index] = item
        } else {
            item.created = now
            item.activity.insert(.init(author: item.creator, text: "created the issue", created: now), at: 0)
            issues.append(item)
        }
        if item.assignee == me && previous?.assignee != me && notifyAssigned {
            inbox.insert(.init(issue: item.id, actor: item.creator, summary: "Assigned to you", priority: true, created: now), at: 0)
        }
        if issueDraft?.id == item.id || otherDrafts?.contains(where: { $0.id == item.id }) == true {
            discardDraft(item.id)
        }
        return true
    }

    @discardableResult
    mutating func save(_ draft: LinearProject, now: Date = Date()) -> Bool {
        var item = draft
        item.title = item.title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !item.title.isEmpty, let team = teams.firstIndex(where: { $0.id == item.team }) else { return false }
        if let start = item.start, let target = item.target, target < start { return false }
        item.modified = now
        if let initiative = item.initiative, !initiatives.contains(initiative) { initiatives.append(initiative) }
        if let index = projects.firstIndex(where: { $0.id == item.id }) {
            let previous = projects[index]
            if previous.updates.first?.id != item.updates.first?.id, let latest = item.updates.first, notifyProjects {
                inbox.insert(.init(project: item.id, actor: latest.author, summary: latest.text,
                                   priority: latest.health != .onTrack, created: latest.created), at: 0)
            }
            projects[index] = item
            let allowed = Set(item.milestones.map(\.id))
            for i in issues.indices where issues[i].project == item.id {
                if let id = issues[i].milestone, !allowed.contains(id) { issues[i].milestone = nil }
            }
        } else {
            item.code = "P-\(item.team)-\(teams[team].projectNumber)"
            teams[team].projectNumber += 1
            projects.append(item)
        }
        return true
    }

    mutating func archiveIssue(_ id: UUID, now: Date = Date()) {
        if let i = issues.firstIndex(where: { $0.id == id }) { issues[i].deleted = now }
        for i in issues.indices where issues[i].parent == id { issues[i].parent = nil }
        recent.removeAll { $0 == id }
    }

    mutating func archiveProject(_ id: UUID, now: Date = Date()) {
        if let i = projects.firstIndex(where: { $0.id == id }) { projects[i].deleted = now }
        pinned.removeAll { $0 == id }
        recent.removeAll { $0 == id }
    }

    mutating func restore(_ id: UUID) {
        if let i = issues.firstIndex(where: { $0.id == id }) { issues[i].deleted = nil }
        if let i = projects.firstIndex(where: { $0.id == id }) { projects[i].deleted = nil }
    }

    mutating func remember(_ id: UUID) {
        recent.removeAll { $0 == id }
        recent.insert(id, at: 0)
        recent = Array(recent.prefix(20))
    }

    mutating func comment(on id: UUID, text: String, author: String? = nil, reply: UUID? = nil, now: Date = Date()) {
        let clean = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty, let i = issues.firstIndex(where: { $0.id == id && $0.deleted == nil }) else { return }
        let person = author ?? me
        let parent = issues[i].comments.contains { $0.id == reply } ? reply : nil
        let message = IssueEvent(author: person, text: clean, comment: true, replyTo: parent, created: now)
        if person == me { commentDrafts?[id] = nil }
        issues[i].activity.append(message)
        issues[i].modified = now
        if person != me && issues[i].subscribed {
            inbox.insert(.init(issue: id, actor: person, summary: clean, priority: clean.contains("@me"), created: now), at: 0)
        }
    }

    private func pendingReminders(for id: UUID, at now: Date) -> [InboxEntry] {
        guard issue(id) != nil else { return [] }
        return inbox.filter {
            $0.isReminder && $0.actor == me && $0.issue == id && !$0.archived && ($0.snoozed ?? .distantPast) > now
        }
    }

    func reminder(for id: UUID, at now: Date = .now) -> InboxEntry? {
        pendingReminders(for: id, at: now).min { ($0.snoozed ?? .distantFuture) < ($1.snoozed ?? .distantFuture) }
    }

    /// Editing or removing a pending reminder also consolidates old duplicate
    /// entries. Previously delivered alerts and snoozed comments are independent.
    @discardableResult
    mutating func setReminder(for id: UUID, on date: Date?, now: Date = .now) -> Bool {
        guard issue(id) != nil else { return false }
        let current = reminder(for: id, at: now)
        if let date {
            guard date > now else { return false }
        } else if current == nil { return false }
        let previous = Set(pendingReminders(for: id, at: now).map(\.id))
        inbox.removeAll { previous.contains($0.id) }
        if let date {
            let entry = InboxEntry(id: current?.id ?? UUID(), issue: id, actor: me, summary: "Reminder",
                                   priority: true, snoozed: date, created: date, reminder: true)
            inbox.insert(entry, at: 0)
        }
        return true
    }

    mutating func updateInbox(_ id: UUID, _ change: (inout InboxEntry) -> Void) {
        if let index = inbox.firstIndex(where: { $0.id == id }) { change(&inbox[index]) }
    }

    mutating func addTeam(_ name: String, prefix: String) -> Bool {
        let title = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let id = Self.identifier(prefix)
        guard !title.isEmpty, !id.isEmpty, team(id) == nil else { return false }
        teams.append(.init(id: id, name: title, icon: "square.grid.2x2"))
        return true
    }

    static func identifier(_ input: String) -> String {
        String(input.uppercased().filter { $0.isASCII && ($0.isLetter || $0.isNumber) }.prefix(5))
    }

    static func local(name: String, team: String, prefix: String, user: String, theme: String) -> Self {
        let code = identifier(prefix)
        let group = LocalTeam(id: code.isEmpty ? "APP" : code, name: team, icon: "square.grid.2x2")
        var workspace = Self(name: name, teams: [group], theme: theme)
        workspace.members[0].name = user
        for (title, detail) in [("Get familiar with Linear", "Open an issue to see its description, activity, and properties."),
                                ("Set up your teams", "Create another team from Teams in the navigation menu."),
                                ("Create your first project", "Group issues with a shared goal. Add milestones and set a target date."),
                                ("Plan your first cycle", "Use the cycle property on each issue to map out the next two weeks.")] {
            var issue = workspace.newIssue()
            issue.title = title
            issue.details = detail
            workspace.save(issue)
        }
        return workspace
    }
}

extension LinearWorkspace {
    func savedComment(_ id: UUID) -> CommentDraft {
        guard let issue = issue(id), var draft = commentDrafts?[id] else { return CommentDraft() }
        if let parent = draft.reply, !issue.comments.contains(where: { $0.id == parent }) { draft.reply = nil }
        return draft
    }

    mutating func draftComment(_ draft: CommentDraft, on id: UUID) {
        guard let item = issue(id) else { return }
        var draft = draft
        if let reply = draft.reply, !item.comments.contains(where: { $0.id == reply }) { draft.reply = nil }
        if draft.reply == nil && draft.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            commentDrafts?[id] = nil
            return
        }
        if commentDrafts == nil { commentDrafts = [:] }
        commentDrafts?[id] = draft
    }

    @discardableResult
    mutating func changeComment(_ comment: UUID, on id: UUID, text: String?, now: Date = .now) -> Bool {
        guard let index = issues.firstIndex(where: { $0.id == id && $0.deleted == nil }),
              let position = issues[index].activity.firstIndex(where: { $0.id == comment }),
              issues[index].activity[position].author == me, issues[index].activity[position].comment else { return false }
        if let text {
            let cleaned = text.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !cleaned.isEmpty else { return false }
            issues[index].activity[position].text = cleaned
            issues[index].activity[position].edited = now
        } else {
            issues[index].activity.remove(at: position)
            for i in issues[index].activity.indices where issues[index].activity[i].replyTo == comment {
                issues[index].activity[i].replyTo = nil
            }
            if commentDrafts?[id]?.reply == comment { commentDrafts?[id]?.reply = nil }
        }
        issues[index].modified = now
        return true
    }

    func connections(to id: UUID) -> [IssueRelation] {
        guard let current = issue(id) else { return [] }
        return (relations ?? []).filter { link in
            guard let other = link.other(id) else { return false }
            return issue(other)?.team == current.team
        }
    }

    func relatedCandidates(for id: UUID, matching query: String) -> [LinearIssue] {
        guard let origin = issue(id) else { return [] }
        let excluded = Set(connections(to: id).compactMap { $0.other(id) })
        return visible(.team(origin.team), filter: IssueFilter(query: query)).filter {
            $0.id != id && !excluded.contains($0.id)
        }
    }

    @discardableResult
    mutating func connect(_ id: UUID, to target: UUID, kind: IssueRelation.Kind, now: Date = .now) -> Bool {
        guard id != target, let origin = issue(id), let other = issue(target), origin.team == other.team,
              !(relations ?? []).contains(where: { $0.other(id) == target }) else { return false }
        let link = IssueRelation(issue: id, target: target, kind: kind)
        if let (a,b) = link.dependency {
            // A blocks B is valid only if B does not already block A,
            // including through intermediate or temporarily archived issues.
            var graph = [UUID: [UUID]]()
            for (from,to) in (relations ?? []).compactMap(\.dependency) { graph[from, default: []].append(to) }
            var stack = [b]
            var visited = Set<UUID>()
            while let next = stack.popLast() {
                guard next != a else { return false }
                if visited.insert(next).inserted { stack += graph[next] ?? [] }
            }
        }
        if relations == nil { relations = [] }
        relations?.append(link)
        logRelation(link, added: true, at: now)
        return true
    }

    mutating func unlink(_ id: UUID, now: Date = .now) {
        guard let link = relations?.first(where: { $0.id == id }) else { return }
        relations?.removeAll { $0.id == id }
        logRelation(link, added: false, at: now)
    }

    private mutating func logRelation(_ link: IssueRelation, added: Bool, at date: Date) {
        for current in [link.issue, link.target] {
            guard let index = issues.firstIndex(where: { $0.id == current }),
                  let other = issue(link.other(current)) else { continue }
            let label = link.label(from: current).rawValue.lowercased()
            let action = added ? "linked \(other.code) (\(label))" : "removed the link to \(other.code)"
            issues[index].activity.append(.init(author: me, text: action, created: date))
            issues[index].modified = date
        }
    }
}

struct LinearDisk {
    let url: URL
    static func library(_ sample: UUID?) throws -> Self {
        let support = try FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask,
                                                  appropriateFor: nil, create: true)
        let scope = sample.map { "Tests/\($0.uuidString)" } ?? "Local"
        return .init(url: support.appendingPathComponent("OpenLinear/\(scope)/workspace.json"))
    }

    func read() throws -> LinearWorkspace? {
        guard FileManager.default.fileExists(atPath: url.path) else { return nil }
        let value = try JSONDecoder().decode(LinearWorkspace.self, from: Data(contentsOf: url))
        guard !value.teams.isEmpty, value.member(value.me) != nil else { throw CocoaError(.fileReadCorruptFile) }
        return value
    }

    /// Publish the validated copy only after its atomic write succeeded. This
    /// keeps the issue number, activity and assignment notification together.
    func recording(_ draft: LinearIssue, in workspace: LinearWorkspace) throws -> LinearWorkspace? {
        var updated = workspace
        guard updated.save(draft) else { return nil }
        try save(updated)
        return updated
    }

    func save(_ value: LinearWorkspace) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try JSONEncoder().encode(value).write(to: url, options: .atomic)
    }
}
