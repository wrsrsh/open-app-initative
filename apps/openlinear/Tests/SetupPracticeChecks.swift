import Foundation

@main
struct SetupPracticeChecks {
    static func checkInboxSetup(_ book: LinearWorkspace) throws {
        let defaults = SetupInboxPreferences()
        precondition(!defaults.projects && defaults.assignments)
        let choices: [(Bool, Bool, [SetupInboxPreferences.Example], String)] = [
            (false, true, [.assignment], "show issue assignments"),
            (false, false, [], "Settings"),
            (true, false, [.project], "show project updates"),
            (true, true, [.project, .assignment], "assignments and project updates")
        ]

        var selection = defaults
        for (projects, assignments, examples, summary) in choices {
            selection.projects = projects
            selection.assignments = assignments
            let preview = selection
            selection.projects.toggle()
            selection.assignments.toggle()
            precondition(preview.examples == examples && preview.summary.contains(summary))
            precondition(preview.id != selection.id)

            var edited = book
            edited.regionalDates = "European Union"
            preview.apply(to: &edited)
            let data = try JSONEncoder().encode(edited)
            var saved = try JSONDecoder().decode(LinearWorkspace.self, from: data)
            precondition(saved.regionalDates == "European Union" && saved.name == "Cedar")
            precondition(saved.notifyProjects == projects && saved.notifyAssigned == assignments)
            precondition(saved.inbox.isEmpty)

            var task = saved.newIssue()
            task.title = "Review outline"
            task.assignee = saved.me
            precondition(saved.save(task))
            var project = LinearProject(title: "Release", team: saved.primaryTeam)
            precondition(saved.save(project))
            project = saved.project(project.id)!
            project.updates.insert(ProjectUpdate(author: saved.me, health: .onTrack, text: "New milestone"), at: 0)
            precondition(saved.save(project))

            precondition(saved.inbox.count == examples.count)
            precondition(saved.inbox.contains { $0.issue == task.id } == assignments)
            precondition(saved.inbox.contains { $0.project == project.id } == projects)
        }
        print("All four Inbox preferences matched their preview, saved workspace and delivered entries")
    }

    static func checkWorkspaceEntry() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let url = folder.appendingPathComponent("workspace.json")
        let disk = LinearDisk(url: url)
        var entry = WorkspaceEntry.setup
        var sample = LinearWorkspace.local(name: "Orchid", team: "Orchid", prefix: "OAK",
                                           user: "Alex", theme: "Dark")
        sample.regionalDates = "European Union"
        PracticeTeammate.add([.mira], to: &sample)
        var preferences = SetupInboxPreferences()
        preferences.projects = false
        preferences.assignments = true
        preferences.apply(to: &sample)
        PullRequestLesson.opened.apply(to: &sample)

        entry.dismissSetup()
        let before = try disk.read()
        precondition(entry == .setup && before == nil)
        let missingParent = LinearDisk(url: folder.appendingPathComponent("block/file.json"))
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try Data([1]).write(to: folder.appendingPathComponent("block"))
        do {
            _ = try entry.accept(sample, on: missingParent)
            preconditionFailure("A failed write advanced setup")
        } catch {
            precondition(entry == .setup && !FileManager.default.fileExists(atPath: url.path))
        }

        guard var current = try entry.accept(sample, on: disk) else {
            preconditionFailure("Open workspace must install the new workspace")
        }
        precondition(entry == .starter && current == sample)
        let reopened = try LinearDisk(url: url).read()
        precondition(reopened == sample && reopened?.teams.count == 1)
        precondition(reopened?.regionalDates == "European Union" && reopened?.theme == "Dark")
        precondition(reopened?.members.count == 2 && reopened?.member(PracticeTeammate.mira.id) != nil)
        precondition(reopened?.notifyAssigned == true && reopened?.notifyProjects == false)
        precondition(reopened?.issues.first(where: { $0.code == "OAK-3" })?.status == .review)
        let doubleOpen = try entry.accept(LinearWorkspace.example(), on: disk)
        precondition(doubleOpen == nil && entry == .starter)

        let starter = StarterIssueFilter()
        var fresh = starter.draft(in: current)
        fresh.title = "Keep the starter edits"
        fresh.assignee = current.me
        let skipped = try disk.recording(starter.draft(in: current), in: current)
        precondition(skipped == nil)
        do {
            _ = try missingParent.recording(fresh, in: current)
            preconditionFailure("A failed edit should not reserve an issue code")
        } catch {
            let unchanged = try disk.read()
            precondition(unchanged == current && current.issue(fresh.id) == nil)
        }

        current = try disk.recording(fresh, in: current)!
        let duplicate = try disk.recording(fresh, in: current)
        precondition(duplicate == nil)
        var updated = current.issue(fresh.id)!
        precondition(updated.code == "OAK-5")
        updated.status = .backlog
        updated.priority = .high
        updated.assignee = PracticeTeammate.mira.id
        current = try disk.recording(updated, in: current)!

        // Simulate losing the entire sheet before Go to Inbox or its close
        // handler can run. The next launch must read the last accepted edit.
        let restored = try LinearDisk(url: url).read()
        precondition(restored == current && restored?.issue(fresh.id)?.status == .backlog)
        precondition(restored?.issue(fresh.id)?.priority == .high)
        precondition(restored?.issue(fresh.id)?.assignee == PracticeTeammate.mira.id)
        precondition(restored?.issues.count == 5 && restored?.teams.first?.next == 6)
        precondition(restored?.inbox.filter { $0.issue == fresh.id }.count == 1)
        precondition(restored?.issue(fresh.id)?.activity.count == 4)
        var lateEntry = WorkspaceEntry.setup
        let protected = try lateEntry.accept(LinearWorkspace.example(), on: disk)
        precondition(protected == current)
        entry.dismissSetup()
        entry.dismissSetup()
        let after = try disk.read()
        precondition(entry == .workspace && after == current)

        let broken = LinearDisk(url: folder.appendingPathComponent("broken.json"))
        let original = Data("synthetic unreadable workspace".utf8)
        try original.write(to: broken.url)
        var freshEntry = WorkspaceEntry.setup
        do {
            _ = try freshEntry.accept(sample, on: broken)
            preconditionFailure("An unreadable workspace must be preserved")
        } catch {
            let retained = try Data(contentsOf: broken.url)
            precondition(freshEntry == .setup && retained == original)
        }
        print("Workspace cancellation, initial acceptance, interruption, retry and duplicate protection passed")
    }

    static func main() throws {
        try checkWorkspaceEntry()
        for profile in SetupPractice.Identity.allCases {
            var practice = SetupPractice()
            practice.advance()
            precondition(practice == SetupPractice())
            practice.choose(profile)
            precondition(profile.address.hasSuffix("@example.invalid"))
            practice.advance()
            practice.advance()
            precondition(practice.stage == .code && practice.selection == nil)
            practice.choose(profile == .alex ? .kai : .alex)
            practice.advance()
            precondition(practice.stage == .code && practice.mismatch)
            practice.choose(profile)
            precondition(!practice.mismatch)
            practice.advance()
            precondition(practice.stage == .complete && practice.profile == profile)
            practice.cancel()
            precondition(practice == SetupPractice())
            practice.choose(profile)
            practice.advance()
            practice.cancel()
            precondition(practice == SetupPractice())
        }
        let book = LinearWorkspace.local(name: "Cedar", team: "Cedar", prefix: "CED", user: "Alex", theme: "Light")
        try checkInboxSetup(book)
        var sample = book
        PracticeTeammate.add([.sam, .mira], to: &sample)
        PracticeTeammate.add([.sam], to: &sample)
        precondition(sample.members.map(\.name) == ["Alex", "Mira Patel", "Sam Reed"])
        var item = sample.newIssue()
        item.title = "Try assignments"
        item.assignee = PracticeTeammate.mira.id
        precondition(sample.save(item))
        precondition(sample.visible(.person(PracticeTeammate.mira.id)).map(\.id) == [item.id])
        let data = try JSONEncoder().encode(sample)
        let text = String(decoding: data, as: UTF8.self)
        precondition(!text.contains("example.invalid") && !text.contains("DEMO-"))
        let restored = try JSONDecoder().decode(LinearWorkspace.self, from: data)
        precondition(restored == sample)
        for step in PullRequestLesson.allCases {
            var workspace = book
            step.apply(to: &workspace)
            let issue = workspace.activeIssues.first { $0.code == "CED-3" }!
            precondition(issue.status == step.status)
            precondition(issue.details.contains("sample pull request #42") == (step != .draft))
            precondition(workspace.activeIssues.count == 4 && workspace.inbox.isEmpty)
            precondition(workspace.visible(.active).count == (step == .merged ? 3 : 4))
            let untouched = workspace
            step.apply(to: &workspace)
            precondition(workspace == untouched)
            precondition(issue.activity.filter { $0.text.contains("moved from") }.count == step.rawValue)
        }
        var noStarter = LinearWorkspace.example()
        let old = noStarter
        PullRequestLesson.merged.apply(to: &noStarter)
        precondition(noStarter == old)
        print("Offline profile selection, mismatch, cancellation, local teammates and sample pull-request states passed")
    }
}
