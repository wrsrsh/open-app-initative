import Foundation

@main
struct WriterChecks {
    static func main() throws {
        var book = WriterLibrary.examples()
        let folder = book.folders.first!.id
        let first = book.linked("01. Into the Rabbit Hole", from: folder)!
        precondition(Markdown.tags(first.text) == ["reading"])
        precondition(Markdown.links(first.text) == ["02. The Pool of Tears"])
        precondition(Markdown.blocks(first.text).first?.kind == .title(1))
        precondition(book.linked("02. THE POOL OF TEARS.txt", from: nil) != nil)
        precondition(WriterStats(book.linked("Field Notes", from: nil)!.text).checked == 1)
        precondition(Markdown.continuation("  - [x] Done") == "  - [ ] ")
        precondition(Markdown.continuation("9. Line") == "10. ")
        precondition(Markdown.continuation("> ") == "")
        let style = Markdown.warnings("Actually I just love tea.", patterns: "tea")
        precondition(style.count == 3)
        precondition(book.uniqueName(first.name, in: folder) == "01. Into the Rabbit Hole 2.txt")
        let other = book.add("Field Notes", in: folder)
        book.removeFolder(folder)
        precondition(book.file(other)?.name == "Field Notes 2.md")
        precondition(book.file(first.id)?.parent == nil)

        var item = Manuscript(name: "Demo.md", text: "🌱 spring")
        let part = (item.text as NSString).range(of: "spring")
        item.annotate(part, as: .ai)
        item.snapshot()
        item.updateText("🌱 spr-ing")
        precondition(item.sources.count == 2)
        precondition(item.sources[1].range == NSRange(location: 7, length: 3))
        item.updateText("🌱 spring")
        precondition(item.sources.count == 1)
        item.updateText("The 🌱 spring")
        precondition(item.sources.first?.range.location == 7)
        item.restore(item.versions[0])
        precondition(item.text == "🌱 spring" && item.sources.first?.range == part)
        item.updateText("# <script>\n**Text** & links.")
        let markup = Markdown.html(item)
        precondition(!markup.contains("<script>") && markup.contains("<strong>Text</strong>") && markup.contains("&amp;"))
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: dir) }
        let disk = WriterDisk(url: dir.appendingPathComponent("library.json"))
        try disk.save(book)
        let restored = try disk.open(sample: false)
        precondition(restored == book)
        print("OpenIAWriter library, Markdown, attribution and history checks passed")
    }
}
