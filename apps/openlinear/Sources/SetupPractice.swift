import Foundation

/// Stable persisted step numbers also drive the seven progress dots in the tour.
/// Identity practice, the initial choice and already accepted issues are never saved.
enum WorkspaceSetupStage: Int, CaseIterable, Codable {
    case choice = 0, demo = 1, workspace = 2, tour = 3, theme = 4, commands = 5
    case tools = 6, team = 7, updates = 8, finish = 9, issues = 10

    var resumeTitle: String? {
        switch self {
        case .workspace: "Workspace details"
        case .tour: "Workspace tour"
        case .theme: "Appearance"
        case .commands: "Command menu"
        case .tools: "Pull request lesson"
        case .team: "Teammates"
        case .updates: "Inbox preferences"
        case .finish: "Review workspace"
        case .choice, .demo, .issues: nil
        }
    }
}

/// An explicit checkpoint, separate from both a workspace and sign-in practice.
/// Only the user's editable display name travels with these workspace choices.
struct WorkspaceSetupDraft: Codable, Equatable, Identifiable {
    private(set) var id = UUID()
    var step: WorkspaceSetupStage
    var name: String
    var prefix: String
    var personal: String
    var region: String
    var theme: String
    var teammates: Set<PracticeTeammate>
    var lesson: PullRequestLesson
    var preferences: SetupInboxPreferences

    var identity: WorkspaceIdentity { WorkspaceIdentity(name: name, customPrefix: prefix) }

    var valid: Bool {
        step.resumeTitle != nil && identity.canCreate &&
            ["United States", "European Union"].contains(region) && ["Light", "Dark"].contains(theme)
    }

    func makeWorkspace() -> LinearWorkspace? {
        guard valid, let code = identity.issuePrefix else { return nil }
        let owner = personal.trimmingCharacters(in: .whitespacesAndNewlines)
        var result = LinearWorkspace.local(name: identity.name, team: identity.name, prefix: code,
                                           user: owner.isEmpty ? "You" : owner, theme: theme)
        PracticeTeammate.add(teammates, to: &result)
        lesson.apply(to: &result)
        preferences.apply(to: &result)
        result.regionalDates = region
        return result
    }

    fileprivate func nextRevision() -> Self {
        var copy = self
        copy.id = UUID()
        return copy
    }
}

extension LinearDisk {
    var setupURL: URL { url.appendingPathExtension("setup") }

    func readSetup() throws -> WorkspaceSetupDraft? {
        guard !FileManager.default.fileExists(atPath: url.path),
              FileManager.default.fileExists(atPath: setupURL.path) else { return nil }
        let item = try JSONDecoder().decode(WorkspaceSetupDraft.self, from: Data(contentsOf: setupURL))
        guard item.valid else { throw CocoaError(.fileReadCorruptFile) }
        return item
    }

    /// A stale presentation must not replace a newer draft or an accepted file.
    /// LinearDesk serializes these operations on the main actor.
    func saveSetup(_ value: WorkspaceSetupDraft, replacing id: UUID?) throws -> WorkspaceSetupDraft {
        guard value.valid, !FileManager.default.fileExists(atPath: url.path),
              try readSetup()?.id == id else { throw CocoaError(.fileWriteUnknown) }
        let copy = value.nextRevision()
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try JSONEncoder().encode(copy).write(to: setupURL, options: .atomic)
        return copy
    }

    func discardSetup(_ id: UUID) throws {
        guard try readSetup()?.id == id else { throw CocoaError(.fileWriteUnknown) }
        try FileManager.default.removeItem(at: setupURL)
    }
}

/// The setup sheet previews choices in memory. Opening the workspace commits
/// the seed once. The starter list and the normal shell then share that file.
enum WorkspaceEntry {
    case setup, starter, workspace

    mutating func accept(_ candidate: LinearWorkspace, on disk: LinearDisk) throws -> LinearWorkspace? {
        guard self == .setup else { return nil }
        // A late setup action must never replace a workspace already accepted
        // in this library, including one owned by another presentation.
        if let existing = try disk.read() {
            self = .starter
            return existing
        }
        guard !candidate.teams.isEmpty, candidate.member(candidate.me) != nil else {
            throw CocoaError(.fileWriteUnknown)
        }
        // Keep the checkpoint through a failed write. Once accepted, the workspace
        // always wins, even if removal was interrupted. Preserve unreadable files.
        let savedDraft = try? disk.readSetup()
        try disk.save(candidate)
        if savedDraft != nil { try? FileManager.default.removeItem(at: disk.setupURL) }
        self = .starter
        return candidate
    }

    mutating func dismissSetup() {
        if self == .starter { self = .workspace }
    }
}

/// The walkthrough accepts only these two fictional identities and their
/// preset examples. Neither the address nor the code enters persisted data.
struct SetupPractice: Equatable {
    enum Identity: String, CaseIterable, Identifiable {
        case alex = "Alex"
        case kai = "Kai"

        var id: String { rawValue }
        var address: String { rawValue.lowercased() + "@example.invalid" }
        var code: String { self == .alex ? "DEMO-248" : "DEMO-731" }
    }

    enum Stage { case address, code, complete }
    private(set) var stage: Stage = .address
    private(set) var profile: Identity?
    private(set) var selection: Identity?
    private(set) var mismatch = false

    mutating func choose(_ identity: Identity) {
        switch stage {
        case .address: profile = identity
        case .code:
            selection = identity
            mismatch = false
        case .complete: return
        }
    }

    mutating func advance() {
        guard let profile else { return }
        switch stage {
        case .address: stage = .code
        case .code:
            guard let selection else { return }
            mismatch = selection != profile
            if !mismatch { stage = .complete }
        case .complete: return
        }
    }

    mutating func cancel() { self = Self() }
}

/// The two choices start with setup defaults and are copied into the new
/// workspace only when setup completes. A preview is a value snapshot.
struct SetupInboxPreferences: Hashable, Identifiable, Codable {
    enum Example: String, Hashable {
        case project = "Project update · New milestone"
        case assignment = "Assigned to you · Review outline"
    }

    var projects = false
    var assignments = true
    var id: Self { self }

    var examples: [Example] {
        var rows: [Example] = []
        if projects { rows.append(.project) }
        if assignments { rows.append(.assignment) }
        return rows
    }

    var summary: String {
        switch (assignments, projects) {
        case (true, true): "Your Inbox will show assignments and project updates."
        case (true, false): "Your Inbox will show issue assignments."
        case (false, true): "Your Inbox will show project updates."
        case (false, false): "You can turn on assignment and project updates in Settings."
        }
    }

    func apply(to workspace: inout LinearWorkspace) {
        workspace.notifyAssigned = assignments
        workspace.notifyProjects = projects
    }
}

enum PracticeTeammate: String, CaseIterable, Identifiable, Codable {
    case mira = "Mira Patel", sam = "Sam Reed", iman = "Iman Lin"

    var id: String { "sample-" + rawValue.lowercased().replacingOccurrences(of: " ", with: "-") }
    var address: String { String(rawValue.lowercased().prefix { $0 != " " }) + "@example.invalid" }
    var person: Person {
        let hue: Double = switch self {
        case .mira: 0.90
        case .sam: 0.12
        case .iman: 0.47
        }
        return Person(id: id, name: rawValue, hue: hue)
    }

    static func add(_ choices: Set<Self>, to workspace: inout LinearWorkspace) {
        for option in allCases where choices.contains(option) {
            guard !workspace.members.contains(where: {
                $0.id == option.id || $0.name.localizedCaseInsensitiveCompare(option.rawValue) == .orderedSame
            }) else { continue }
            workspace.members.append(option.person)
        }
    }
}

/// An opt-in lesson built from a new workspace's starter issues. Nothing
/// reads a repository, requests a credential or connects to a service.
enum PullRequestLesson: Int, CaseIterable, Codable {
    case draft, opened, merged, reverted

    var status: Workflow {
        switch self {
        case .draft, .reverted: .todo
        case .opened: .review
        case .merged: .done
        }
    }

    var title: String {
        switch self {
        case .draft: "Draft"
        case .opened: "Open"
        case .merged: "Merged"
        case .reverted: "Reverted"
        }
    }

    var next: Self? { Self(rawValue: rawValue + 1) }

    func apply(to workspace: inout LinearWorkspace) {
        guard self != .draft,
              var issue = workspace.activeIssues.first(where: { $0.code == workspace.primaryTeam + "-3" }),
              issue.status == .todo, issue.activity.count == 1 else { return }
        let key = issue.id
        issue.details += "\n\nLinked to sample pull request #42."
        for event in Self.allCases where event.rawValue > 0 && event.rawValue <= rawValue {
            issue.status = event.status
            guard workspace.save(issue), let saved = workspace.issue(key) else { return }
            issue = saved
        }
    }
}
