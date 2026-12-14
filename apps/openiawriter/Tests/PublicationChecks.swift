import Foundation

@main
struct PublicationChecks {
    static func main() throws {
        let sample = WriterLibrary.examples().linked("Walking the river", from: nil)!
        let blocks = Markdown.blocks(sample.text)
        let links = blocks.flatMap(\.printRuns).compactMap(\.destination)
        precondition(links.map(\.absoluteString) == ["https://example.org/archive/river", "https://example.org/archive/walks"])
        let counts = WriterStats(sample.text, rendered: true)
        precondition(counts.tasks == 3 && counts.checked == 1)
        precondition(counts.words < WriterStats(sample.text).words && counts.words > 350)
        let article = "[Home](https://example.org/a?b=2&c=3) **Bold** and _simple_ ~~old~~ [[A|title]]."
        let runs = WriterRun.inline(article)
        precondition(runs.map(\.text).joined() == "Home Bold and simple old title.")
        precondition(runs.contains { $0.bold && $0.text == "Bold" })
        precondition(runs.contains { $0.italic && $0.text == "simple" })
        precondition(runs.contains { $0.struck && $0.text == "old" })
        precondition(runs.compactMap(\.destination).count == 1)
        precondition(WriterStats(article, rendered: true).words == 6)
        let literal = String(UnicodeScalar(96)) + "**not bold**" + String(UnicodeScalar(96))
        precondition(WriterRun.inline(literal) == [WriterRun(text: "**not bold**", code: true)])
        let unsafe = "[Locked](file:///tmp/private.md) [Bad](javascript:run) [Credentials](https://someone@example.org/)"
        precondition(WriterRun.inline(unsafe).compactMap(\.destination).isEmpty)
        let html = Markdown.html(Manuscript(name: "Print.md", text: article + "\n" + unsafe))
        precondition(html.contains("href=\"https://example.org/a?b=2&amp;c=3\""))
        precondition(html.contains("<del>old</del>") && !html.contains("javascript:"))
        var headings = HeadingNumbers()
        precondition([1,2,2,3,2,1,2].map { headings.next(level: $0) } == ["1","1.1","1.2","1.2.1","1.3","2","2.1"])
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let exchange = WriterExchange(folder: folder)
        let bad = Data("%PDF-1.3\n".utf8)
        do { _ = try exchange.savePDF(name: sample.name, data: bad); preconditionFailure("Accepted truncated data") }
        catch WriterExchange.Issue.notPDF {}
        // Exercise the copy contract with a marked payload. PDFKit validates
        // the actual rendered pages and link annotations in the device flow.
        let bytes = Data("%PDF-1.3\n%%EOF".utf8)
        let first = try exchange.savePDF(name: sample.name, data: bytes)
        let second = try exchange.savePDF(name: sample.name, data: bytes)
        precondition(first.lastPathComponent == "Walking the river.pdf")
        precondition(second.lastPathComponent == "Walking the river 2.pdf")
        let printCopies = try exchange.printCopies()
        let editable = try exchange.items()
        precondition(printCopies.count == 2 && editable.isEmpty)
        print("Visible statistics, safe destinations, inline styling, numbered headings and collision-free PDF copies passed.")
    }
}
