import Foundation

@main
struct WikilinkChecks {
    static func main() throws {
        var book = WriterLibrary()
        let group = WriterFolder(name: "Field")
        let child = WriterFolder(name: "Day", parent: group.id)
        let other = WriterFolder(name: "Cabin", parent: group.id)
        book.folders = [group, child, other]
        let root = book.add("Notes")
        let deep = book.add("Notes", in: child.id)
        precondition(book.linked("Notes", from: group.id)?.id == deep)
        precondition(book.linked("On My iPhone: Notes", from: group.id)?.id == root)
        precondition(book.linked("/Notes", from: child.id)?.id == root)
        precondition(book.linked("Field/Day/Notes", from: nil)?.id == deep)
        let second = book.add("Notes", in: other.id)
        precondition(book.linked("Notes", from: group.id) == nil)
        precondition(Set(book.linkCandidates("Notes", from: group.id).map(\.id)) == [deep, second])
        precondition(book.shortestLink(to: book.file(deep)!, from: group.id) == "Day/Notes")
        let closest = book.add("Notes.txt", in: group.id)
        precondition(book.linked("Notes", from: group.id)?.id == closest)
        precondition(book.linked("Notes.md", from: child.id)?.id == deep)
        let source = "📝 See [[Day/Notes | today's notes]] and [[Notes]]. \u{60}[[code]]\u{60} \\[[escaped]]"
        let links = Markdown.wikilinks(source)
        precondition(links.count == 2 && links[0].label == "today's notes")
        precondition(Markdown.links(source) == ["Day/Notes", "Notes"])
        precondition(Markdown.displayingLinks(source).hasPrefix("📝 See today's notes and Notes."))
        let html = Markdown.html(Manuscript(name: "Test.md", text: "[[private title | public label]]"))
        precondition(!html.contains("private title") && html.contains("public label"))
        let sample = "📝 [[Day/No]]"
        let search = Markdown.unfinishedLink(sample, caret: NSRange(location: sample.utf16.count - 2, length: 0))
        precondition(search?.query == "Day/No")
        precondition((sample as NSString).substring(with: search!.span) == "[[Day/No]]")
        var file = book.file(deep)!
        file.name = "Journal.md"
        book.put(file)
        let saved = try JSONEncoder().encode(book)
        book = try JSONDecoder().decode(WriterLibrary.self, from: saved)
        precondition(book.linked("Day/Notes", from: group.id)?.id == deep)
        precondition(book.linked("Journal | log", from: group.id)?.id == deep)
        let replacement = book.add("Notes.md", in: child.id)
        precondition(book.linked("Day/Notes", from: group.id)?.id == replacement)
        precondition(book.linked("../Notes", from: group.id) == nil)
        print("Wikilinks passed: nearest folder, ambiguous names, aliases, rename, code spans, Unicode and export")
    }
}
