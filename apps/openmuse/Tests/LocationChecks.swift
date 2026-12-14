import Foundation

enum LocationChecks {
    static func run() throws {
        var work = MuseWorkspace(title: "Home")
        let root = work.root
        let a = work.store(MuseCard(.board, "Field studies"))
        let b = work.store(MuseCard(.board, "Audio"))
        let inner = work.store(MuseCard(.board, "Morning"))
        let orphan = work.store(MuseCard(.board, "Drafts"), capture: true)
        let paper = work.store(MuseCard(.text, "Observation", text: "Rain by six."))
        let loose = work.store(MuseCard(.text, "Bridge", text: "East bridge."), capture: true)
        work.place(a, on: root)
        work.place(b, on: root)
        work.place(inner, on: a)
        work.place(inner, on: b)
        let original = work.place(paper, on: inner)!
        let link = work.place(paper, on: a)!
        let another = work.place(paper, on: a)!
        let hidden = work.place(paper, on: orphan)!
        let list = CardLocations(work)
        precondition(list[paper].map(\.id) == [link, another, original, hidden])
        precondition(list[paper].map(\.path) == [
            "Home › Field studies · 1", "Home › Field studies · 2",
            "Home › Field studies › Morning", "Drafts"
        ])
        precondition(list[loose].isEmpty && list[root].isEmpty)
        precondition(CardLocations(work, preferred: inner)[paper].first?.id == original)
        precondition(CardLocations(work, preferred: orphan)[paper].first?.id == hidden)
        precondition(work.path(to: inner) == [root, a, inner])
        let phrase = "Mist lifting."
        var history = MuseHistory(work)
        history.edit { $0.cards[paper]?.text = phrase }
        history.edit { $0.detach(link, from: a, toInbox: false) }
        let changed = CardLocations(history.workspace)
        precondition(changed[paper].first?.id == another)
        precondition(changed[paper].first?.path == "Home › Field studies")
        precondition(history.workspace.search("mist").map(\.id) == [paper])
        history.undo()
        precondition(CardLocations(history.workspace)[paper] == list[paper])
        history.redo()
        history.edit {
            $0.detach(another, from: a, toInbox: false)
            $0.detach(hidden, from: orphan, toInbox: false)
        }
        let data = try JSONEncoder().encode(history.workspace)
        let restored = try JSONDecoder().decode(MuseWorkspace.self, from: data)
        precondition(restored.valid && restored.cards[paper]?.text == phrase)
        precondition(CardLocations(restored)[paper].map(\.id) == [original])
        print("Verified search paths, repeated placements, inbox-only boards and linked edits after removal and reload")
    }
}
