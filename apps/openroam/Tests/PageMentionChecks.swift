import Foundation

@main
struct PageMentionChecks {
    static func main() throws {
        let rule = PageMention("Sea")!
        let quoted = String(UnicodeScalar(96)) + "Sea" + String(UnicodeScalar(96))
        let protected = ["Seashell", "Seattle", "NorthSea", "Sea_2", "Sea3", "Undersea", "Seaweed",
                         "[[Sea]]", "[[North Sea]]", "#Sea", "#[[Sea]]", "((Sea))", quoted,
                         "[Sea](https://example.net/Sea)", "sea@example.net", "https://example.com/Sea"]
        for value in protected { precondition(rule.linked(value) == value, value) }
        precondition(PageMention("") == nil && PageMention("Bad]]") == nil && PageMention("a\nb") == nil)
        precondition(rule.linked("🌊 sea, SEA & [Sea](https://example.com) #Sea") ==
                     "🌊 [[Sea]], [[Sea]] & [Sea](https://example.com) #Sea")
        let rule2 = PageMention("Café Méliès")!
        precondition(rule2.linked("At Café Méliès!") == "At [[Café Méliès]]!")
        var graph = NoteGraph(name: "Coast")
        let sea = graph.ensure("Sea")
        let first = graph.ensure("Trip")
        let second = graph.ensure("Captures")
        let discarded = graph.ensure("Scraps")
        graph.update(sea) { $0.append("Sea") }
        graph.update(first) { page in
            let root = page.append("Search for seashells")
            page.append("{{[[TODO]]}} Visit the sea.", after: root, child: true)
            page.append("Start at [[Sea]] and return to Sea")
        }
        graph.update(second) { $0.append("Sea and surf") }
        graph.update(discarded) { $0.append("Sea"); $0.trashed = Date() }
        let pending = graph.plainMentions(of: sea)
        precondition(pending.count == 3 && Set(pending.map(\.page)) == [first,second])
        graph.update(second) { $0.blocks[0].text = "Revised Sea notes" }
        precondition(graph.linkMentions(of: sea, in: pending + pending) == 2)
        precondition(graph.linkMentions(of: sea, in: pending) == 0)
        let child = graph.page(first)!.blocks[1]
        precondition(child.level == 1 && child.task == .open && child.body == "Visit the [[Sea]].")
        precondition(graph.backlinks(to: sea).count == 2)
        precondition(graph.plainMentions(of: sea).count == 1)
        let remaining = graph.plainMentions(of: sea)
        precondition(graph.linkMentions(of: sea, in: remaining) == 1)
        precondition(graph.plainMentions(of: sea).isEmpty)
        precondition(graph.backlinks(to: sea).count == 3)
        precondition(graph.rename(sea, to: "Sea Studies"))
        precondition(graph.page(first)!.blocks[2].text == "Start at [[Sea Studies]] and return to [[Sea Studies]]")
        precondition(graph.page(second)!.blocks[0].id == remaining[0].id)
        precondition(graph.backlinks(to: sea).count == 3)
        graph.update(second) { $0.blocks[0].text = "Edited away" }
        precondition(graph.backlinks(to: sea).count == 2)
        graph.update(sea) { $0.trashed = Date() }
        precondition(graph.plainMentions(of: sea).isEmpty && graph.linkMentions(of: sea, in: pending) == 0)
        print("Plain mentions, protected Markdown, tags, case matching, stale edits, link conversion and rename checks passed.")
    }
}
