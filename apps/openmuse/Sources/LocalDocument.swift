import Foundation

enum MuseDocument {
    /// The asset copy is made before a security-scoped URL is relinquished.
    /// Check both metadata and loaded bytes in case the provider changed it.
    static func contents(of file: URL, limit: Int = 64_000_000) throws -> Data {
        let info = try file.resourceValues(forKeys: [.fileSizeKey, .isRegularFileKey])
        guard info.isRegularFile == true else { throw CocoaError(.fileReadUnsupportedScheme) }
        guard (info.fileSize ?? 0) <= limit else { throw CocoaError(.fileReadTooLarge) }
        let bytes = try Data(contentsOf: file)
        guard !bytes.isEmpty else { throw CocoaError(.fileReadCorruptFile) }
        guard bytes.count <= limit else { throw CocoaError(.fileReadTooLarge) }
        return bytes
    }
}

extension MuseWorkspace {
    /// Start each page or text excerpt at the original document. Repeatedly
    /// keeping a page must not build a chain of titles or duplicate file bytes.
    func excerpt(of id: UUID, page: Int, count: Int, text: String = "") -> MuseCard? {
        guard page >= 0, page < count, var source = cards[id],
              source.kind == .pdf || source.kind == .fieldPaper else { return nil }
        var seen: Set<UUID> = [source.id]
        while let parent = source.excerptSource {
            guard seen.insert(parent).inserted, let next = cards[parent], next.kind == source.kind else {
                return nil
            }
            source = next
        }
        if source.kind == .pdf && source.asset == nil { return nil }
        if source.kind == .fieldPaper && page > 1 { return nil }
        let selection = text.trimmingCharacters(in: .whitespacesAndNewlines)
        var item = MuseCard(selection.isEmpty ? source.kind : .text,
                            "\(source.title) · p. \(page + 1)", text: selection)
        item.page = page
        item.excerptSource = source.id
        if selection.isEmpty {
            item.asset = source.asset
            item.type = source.type
        }
        return item
    }
}
