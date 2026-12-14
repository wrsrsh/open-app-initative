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

    static func main() throws {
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
