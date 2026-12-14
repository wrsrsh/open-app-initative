import Foundation

@main enum DiscussionChecks {
    static func main() throws {
        var book = LinearWorkspace.example()
        func lookup(_ code: String) -> LinearIssue { book.activeIssues.first { $0.code == code }! }
        let one = lookup("HBT-1"), two = lookup("HBT-2"), three = lookup("HBT-3"), other = lookup("MOB-217")
        let first = one.comments[0]
        let draft = CommentDraft(text: " Unsent @mira\nKeep the form short.", reply: first.id)
        book.draftComment(draft, on: one.id)
        precondition(book.savedComment(one.id) == draft && book.savedComment(two.id) == .init())
        precondition(!book.issue(one.id)!.matches("Unsent"))
        let restored = try JSONDecoder().decode(LinearWorkspace.self, from: JSONEncoder().encode(book))
        precondition(restored.savedComment(one.id) == draft && restored.savedComment(two.id) == .init())
        let count = book.inbox.count
        book.comment(on: one.id, text: draft.text, reply: first.id)
        precondition(book.savedComment(one.id) == .init() && book.inbox.count == count)
        let latest = book.issue(one.id)!.comments.last!
        precondition(latest.replyTo == first.id)
        precondition(!book.changeComment(first.id, on: one.id, text: "Cannot edit a teammate’s message"))
        precondition(book.changeComment(latest.id, on: one.id, text: "Good to go."))
        precondition(book.issue(one.id)!.comments.last!.edited != nil)
        book.comment(on: one.id, text: "Great!", reply: latest.id)
        book.draftComment(CommentDraft(text: "Next draft", reply: latest.id), on: one.id)
        precondition(book.changeComment(latest.id, on: one.id, text: nil))
        precondition(book.issue(one.id)!.comments.last?.replyTo == nil)
        precondition(book.savedComment(one.id).reply == nil && book.savedComment(one.id).text == "Next draft")
        precondition(!book.connect(one.id, to: one.id, kind: .related))
        precondition(!book.connect(one.id, to: other.id, kind: .related))
        precondition(book.connect(one.id, to: two.id, kind: .blocks))
        precondition(!book.connect(two.id, to: one.id, kind: .related))
        precondition(book.connect(three.id, to: two.id, kind: .blocked))
        precondition(!book.connect(three.id, to: one.id, kind: .blocks))
        precondition(book.connections(to: two.id).map { $0.label(from: two.id) } == [.blocked, .blocks])
        precondition(book.relatedCandidates(for: one.id, matching: "HBT 3").first?.id == three.id)
        precondition(book.relatedCandidates(for: one.id, matching: "MOB").isEmpty)
        let relation = book.connections(to: one.id).first!
        book.archiveIssue(two.id)
        precondition(book.connections(to: one.id).isEmpty)
        book.restore(two.id)
        precondition(book.connections(to: one.id).first == relation)
        book.unlink(relation.id)
        precondition(book.connections(to: one.id).isEmpty && book.connections(to: two.id).count == 1)
        var fake = book.newIssue(team: "HBT")
        fake.title = "Mentions HBT-1"
        fake.priority = .urgent
        precondition(book.save(fake))
        precondition(book.visible(.all, filter: IssueFilter(query: " hbt-1 ")).first?.id == one.id)
        precondition(book.visible(.all, filter: IssueFilter(query: "hbt1")).first?.id == one.id)
        print("Local reply drafts, comment ownership, links, dependencies, team boundaries and identifier search passed.")
    }
}
