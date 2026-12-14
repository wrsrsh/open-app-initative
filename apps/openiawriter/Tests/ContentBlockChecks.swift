import Foundation

@main
struct ContentBlockChecks {
    static func main() {
        let folder = WriterFolder(name: "Chapters")
        var book = WriterLibrary(folders: [folder])
        let summary = book.add("Outline.md", text: "# Outline\n\n/Chapters/One.md\n\n/Two.txt")
        let one = book.add("One.md", text: "## First\n- [ ] Check 📓\n../Two.txt", in: folder.id)
        let two = book.add("Two.txt", text: "Résumé")
        var value = book.file(two)!
        value.annotate(NSRange(location: 0, length: value.text.utf16.count), as: .reference)
        book.put(value)
        var result = book.assemble(book.file(summary)!)
        precondition(result.problems.isEmpty)
        precondition(result.document.text == "# Outline\n\n## First\n- [ ] Check 📓\nRésumé\n\nRésumé")
        precondition(result.document.sources.count == 2)
        let task = Markdown.blocks(result.document.text).first { $0.kind == .task(false) }!
        let origin = result.origins[task.range.location]!
        precondition(origin.id == one && origin.offset == "## First\n".utf16.count)
        value.text = "/Outline.md\n/Missing.md"
        value.sources = []
        book.put(value)
        result = book.assemble(book.file(summary)!)
        precondition(result.problems.contains("Circular content · Outline.md"))
        precondition(result.problems.contains("Missing content · Missing.md"))
        precondition(book.resolveContent("../../Outside.md", from: folder.id) == nil)
        let fenced = Manuscript(name: "Code.md", text: "~~~\n/Outline.md\n~~~")
        precondition(book.assemble(fenced).document == fenced)
        print("OpenIAWriter include paths, origin offsets, attribution, cycles and missing documents passed")
    }
}
