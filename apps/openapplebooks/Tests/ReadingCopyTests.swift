import Foundation

@main
enum ReadingCopyTests {
    static func main() throws {
        let fm = FileManager.default
        let root = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? fm.removeItem(at: root) }
        let saved = root.appendingPathComponent("saved")
        let guest = root.appendingPathComponent("guest")
        for bad in ["", ".", "..", "ab/def", "../shared", ".hidden", "a.b", "file:", "a b", String(repeating: "x", count: 90)] {
            precondition(ReadingCopy(directory: saved, identifier: bad, revision: "1") == nil)
        }
        let copy = ReadingCopy(directory: saved, identifier: "pride", revision: "1")!
        let fresh = ReadingCopy(directory: saved, identifier: "pride", revision: "2")!
        let second = ReadingCopy(directory: guest, identifier: "pride", revision: "1")!
        let passage = "Dash — e\u{301} 🦢\nNext line.\n"
        let text = Publication(chapters: (1...61).map { index in
            Chapter(title: "Chapter \(index)", text: String(repeating: passage, count: 450))
        }, title: "Pride and Prejudice", author: "Jane Austen")
        precondition(copy.load() == nil)
        try copy.store(text)
        precondition(copy.load() == text && copy.byteCount > 500_000)
        precondition(fresh.load() == nil && second.load() == nil)
        try second.store(text)
        let sentinel = saved.appendingPathComponent("reading-progress.json")
        try Data("preserve".utf8).write(to: sentinel)
        do {
            try copy.store(Publication(chapters: []))
            preconditionFailure("Empty text overwrote a readable copy")
        } catch let error as CocoaError {
            precondition(error.code == .fileReadCorruptFile)
        }
        precondition(copy.load() == text)
        try copy.remove()
        try copy.remove()
        precondition(copy.byteCount == 0 && copy.load() == nil && second.load() == text)
        let marker = try Data(contentsOf: sentinel)
        precondition(marker == Data("preserve".utf8))
        try Data("broken index".utf8).write(to: saved.appendingPathComponent("pride.json"))
        precondition(copy.load() == nil)
        try fresh.store(text)
        precondition(fresh.load() == text && copy.load() == nil)
        print("Reading copy round trip, 61 chapters, path validation, revision change, isolation, recovery and idempotent removal passed.")
    }
}
