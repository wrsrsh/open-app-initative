import Foundation

extension Bookshelf {
    /// Imports remain user files. Only indexes derived from the catalog are replaceable.
    func readingCopy(_ book: Book) -> ReadingCopy? {
        guard book.kind == .ebook, book.imported == nil, Book.catalog.contains(book), let url = book.url else { return nil }
        let root = URL.cachesDirectory.appendingPathComponent(Self.isStudying ? "UITestReadingCopies" : "ReadingCopies")
            .appendingPathComponent(guest ? "Guest" : "Reader")
        let size = (try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "1"
        return ReadingCopy(directory: root, identifier: book.id, revision: "text-v1-\(version)-\(size)")
    }

    func hasCopy(_ book: Book) -> Bool {
        owns(book) && state(book).copyRemoved != true && (readingCopy(book)?.byteCount ?? 0) > 0
    }

    func offload(_ book: Book) {
        guard owns(book), let copy = readingCopy(book), reader != book else { return }
        do {
            try copy.remove()
            data.reads[book.id, default: ReadingState()].copyRemoved = true
            data.recent.removeAll { $0 == book.id }
            notification = ShelfNotice(title: "Removed Reading Copy")
        } catch { alert = error.localizedDescription }
    }
}
