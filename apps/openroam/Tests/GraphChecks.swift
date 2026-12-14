import Foundation

@main
struct GraphChecks {
    static func main() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        for (day, suffix) in [(1, "st"), (2, "nd"), (3, "rd"), (11, "th"), (13, "th"), (21, "st"), (31, "st")] {
            let date = calendar.date(from: .init(year: 2022, month: 3, day: day))!
            precondition(RoamDate.title(date, calendar: calendar) == "March \(day)\(suffix), 2022")
        }
        var page = OutlinePage(title: "Tree")
        let a = page.append("A")
        let b = page.append("B")
        let c = page.append("C", after: b, child: true)
        let d = page.append("D")
        page.adjust(b, indent: true)
        precondition(page.blocks.map(\.level) == [0, 1, 2, 0])
        page.blocks[0].folded = true
        precondition(page.visible().map(\.id) == [a, d])
        precondition(page.visible(root: b).map(\.id) == [b, c])
        page.adjust(b, indent: false)
        precondition(page.blocks.map(\.level) == [0, 0, 1, 0])
        page.move(b, before: c)
        precondition(page.blocks.map(\.id) == [a, b, c, d])
        page.move(b, before: a)
        precondition(page.blocks.map(\.id) == [b, c, a, d])
        let removed = page.take(b)
        precondition(removed.map(\.level) == [0, 1] && page.blocks.map(\.id) == [a, d])

        var graph = NoteGraph.example()
        let group = graph.page(named: "Reading Group")!
        let field = graph.page(named: "Field Notes")!
        let research = graph.page(named: "research")!
        precondition(graph.backlinks(to: research.id).count == 1)
        precondition(graph.unlinked(to: research.id).count == 1)
        precondition(!graph.rename(field.id, to: group.title))
        precondition(graph.rename(research.id, to: "Field Work"))
        precondition(graph.page(field.id)!.blocks[1].text.contains("#[[Field Work]]"))
        let next = graph.ensure("Next")
        let link = field.blocks[2].reference
        graph.update(next) { $0.append("Linked \(link)") }
        precondition(graph.backlinks(to: field.id).count == 2)
        precondition(graph.resolve(field.blocks[2].uid)?.block.text == "{{[[TODO]]}} Bring the library books")
        graph.update(field.id) { $0.blocks[2].toggle() }
        precondition(graph.page(field.id)?.blocks[2].checked == true)
        graph.relocate(field.blocks[0].id, from: field.id, to: next)
        precondition(graph.page(next)!.blocks.map(\.level) == [0, 0, 1])
        precondition(graph.backlinks(to: group.id).first?.page == next)
        let now = Date()
        let entry = graph.capture("Two lines\nSome [[New Page]]", into: next, at: now)
        precondition(entry == graph.captures.first?.block)
        precondition(graph.page(next)!.blocks.suffix(3).map(\.level) == [0, 1, 1])
        precondition(graph.page(named: "new page") != nil)
        precondition(graph.page(named: RoamDate.title(now))?.daily != nil)
        precondition(graph.capture("  ", into: next) == nil)
        var book = RoamLibrary(graph: graph)
        precondition(book.create("Serena_Cearra") == nil)
        precondition(book.create("Private") != nil && book.graph.pages.isEmpty)
        precondition(book.graphs.first?.pages.isEmpty == false)
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let disk = RoamDisk(url: folder.appendingPathComponent("test.json"))
        try disk.save(book)
        let restored = try disk.open(sample: false)
        precondition(book == restored)
        print("OpenRoam graph, outline, backlink, capture and persistence checks passed")
    }
}
