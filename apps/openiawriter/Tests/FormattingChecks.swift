import Foundation

@main struct FormattingChecks {
    static func main() {
        func verify(_ edit: WriterTextEdit?, in text: String, expected: String) {
            guard let edit else { preconditionFailure("Missing edit") }
            precondition(edit.applying(to: text) == expected)
            precondition(edit.inverse.applying(to: expected) == text)
            precondition(edit.inverse.after == edit.before)
        }
        let source = "Walk 🎧 by the river"
        let selected = (source as NSString).range(of: "🎧 by")
        let emphasis = WriterTextEdit.wrap(source, selection: selected, start: "**", end: "**")!
        let highlighted = "Walk **🎧 by** the river"
        verify(emphasis, in: source, expected: highlighted)
        verify(WriterTextEdit.wrap(highlighted, selection: emphasis.after, start: "**", end: "**"),
               in: highlighted, expected: source)
        precondition(emphasis.applying(to: "Walk on the river") == nil)
        let word = (source as NSString).range(of: "river")
        let link = WriterTextEdit.link(source, selection: word, label: "", address: "https://example.org/river")!
        verify(link, in: source, expected: "Walk 🎧 by the [river](https://example.org/river)")
        precondition(WriterTextEdit.link(source, selection: word, label: "", address: "file:///tmp/local") == nil)
        let empty = NSRange(location: 0, length: 0)
        let placeholder = WriterTextEdit.wrap("", selection: empty, start: "*", end: "*")!
        verify(placeholder, in: "", expected: "**")
        precondition(placeholder.after == NSRange(location: 1, length: 0))
        let lines = "🍵 Tea\n  Coffee\n\nMilk"
        let all = NSRange(location: 0, length: lines.utf16.count)
        let tasks = WriterTextEdit.prefix(lines, selection: all, marker: "- [ ] ")!
        let list = "- [ ] 🍵 Tea\n  - [ ] Coffee\n\n- [ ] Milk"
        verify(tasks, in: lines, expected: list)
        verify(WriterTextEdit.prefix(list, selection: tasks.after, marker: "- [ ] "), in: list, expected: lines)
        verify(WriterTextEdit.prefix("", selection: empty, marker: "# "), in: "", expected: "# ")
        verify(WriterTextEdit.prefix("A\r\nB", selection: NSRange(location: 0, length: 4), marker: "> "),
               in: "A\r\nB", expected: "> A\r\n> B")
        let notes = "One.\n\nLast 🧑‍🌾"
        let blank = WriterPassage(notes, selection: NSRange(location: 5, length: 0))
        precondition(blank.paragraph == NSRange(location: 5, length: 0))
        let last = WriterPassage(notes, selection: NSRange(location: notes.utf16.count, length: 0))
        precondition((notes as NSString).substring(with: last.paragraph) == "Last 🧑‍🌾")
        precondition(last.cursor == (notes as NSString).range(of: "🧑‍🌾").location)
        precondition(WriterPassage("", selection: empty).paragraph == empty)
        precondition(WriterTextEdit.wrap(source, selection: NSRange(location: 6, length: 0), start: "*", end: "*") == nil)
        print("Reversible selection edits, multiline formatting, safe web links and Unicode paragraph focus passed.")
    }
}
