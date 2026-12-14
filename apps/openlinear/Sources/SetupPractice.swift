import Foundation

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
        try disk.save(candidate)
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
struct SetupInboxPreferences: Hashable, Identifiable {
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

enum PracticeTeammate: String, CaseIterable, Identifiable {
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
enum PullRequestLesson: Int, CaseIterable {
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
