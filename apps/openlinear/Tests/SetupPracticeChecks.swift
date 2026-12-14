import Foundation

@main
struct SetupPracticeChecks {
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
