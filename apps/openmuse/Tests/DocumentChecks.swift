import Foundation

enum DocumentChecks {
    static func run() throws {
        let manager = FileManager.default
        let base = manager.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? manager.removeItem(at: base) }
        try manager.createDirectory(at: base, withIntermediateDirectories: true)
        let input = base.appendingPathComponent("Observations.txt")
        let original = Data("The tide receded by 08:15.".utf8)
        try original.write(to: input)
        let bytes = try MuseDocument.contents(of: input)
        precondition(bytes == original)
        let archive = MuseArchive(folder: base.appendingPathComponent("My notebook"))
        let payload = MuseDelivery(kind: .file, name: input.lastPathComponent, bytes: bytes)
        try archive.saveBytes(payload)
        var work = MuseWorkspace(title: "Cabinet")
        let fileCard = work.store(MuseCard(delivery: payload))
        work.place(fileCard, on: work.root)
        let web = MuseCard(.link, "Field notebook", text: "https://example.org/coast")
        work.store(web)
        work.place(web.id, on: work.root)
        try archive.save(work)

        func reject(_ source: URL, limit: Int = 64_000_000) {
            do {
                _ = try MuseDocument.contents(of: source, limit: limit)
                preconditionFailure("Expected an import error")
            } catch {}
        }
        reject(input, limit: bytes.count - 1)
        try Data().write(to: input)
        reject(input)
        try manager.removeItem(at: input)
        reject(input)
        reject(base)
        let persisted = try archive.load()
        let savedBytes = try Data(contentsOf: archive.file(for: fileCard))
        precondition(persisted == work && savedBytes == original)
        print("Verified local document and URL copies after missing, empty, oversized and directory imports")

        let paper = work.store(MuseCard(.fieldPaper, "Field journal"))
        let page = work.excerpt(of: paper, page: 1, count: 2)!
        precondition(page.kind == .fieldPaper && page.page == 1 && page.title == "Field journal · p. 2")
        precondition(work.excerpt(of: paper, page: -1, count: 2) == nil)
        precondition(work.excerpt(of: paper, page: 2, count: 2) == nil)
        precondition(work.excerpt(of: paper, page: 3, count: 4) == nil)
        let ref = work.store(page)
        work.place(ref, on: work.root)
        let firstPage = work.excerpt(of: ref, page: 0, count: 2)!
        precondition(firstPage.title == "Field journal · p. 1" && firstPage.excerptSource == paper)
        precondition(work.excerpt(of: web.id, page: 0, count: 2) == nil)
        work.discardUnreferenced()
        precondition(work.cards[paper] != nil && work.valid)

        var document = MuseCard(.pdf, "Transect")
        document.asset = fileCard
        document.type = "com.adobe.pdf"
        let source = work.store(document)
        let pageCard = work.excerpt(of: source, page: 3, count: 17, text: "\n ")!
        precondition(pageCard.kind == .pdf && pageCard.asset == document.asset)
        precondition(pageCard.type == document.type && pageCard.excerptSource == source)
        let kept = work.store(pageCard)
        work.place(kept, on: work.root)
        let quote = work.excerpt(of: kept, page: 6, count: 17, text: "   Incoming tide. \n")!
        precondition(quote.kind == .text && quote.text == "Incoming tide." && quote.asset == nil)
        precondition(quote.title == "Transect · p. 7" && quote.excerptSource == source)
        work.store(quote, capture: true)
        var corrupted = work
        corrupted.cards[source]?.excerptSource = kept
        precondition(corrupted.excerpt(of: kept, page: 0, count: 17) == nil)
        corrupted.cards[source]?.excerptSource = web.id
        precondition(corrupted.excerpt(of: kept, page: 0, count: 17) == nil)
        try archive.save(work)
        let reopened = try archive.load()
        precondition(reopened.cards[ref] == page && reopened.cards[kept] == pageCard)
        precondition(reopened.cards[paper]?.page == nil && reopened.cards[source] == document)
        print("Verified repeatable page references, quote text, source integrity and rejected document cycles")
    }
}
