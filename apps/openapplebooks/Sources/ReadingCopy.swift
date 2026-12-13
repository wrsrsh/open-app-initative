import Foundation

struct Chapter: Codable, Equatable, Sendable {
    let title: String
    let text: String
}

struct Publication: Codable, Equatable, Sendable {
    var chapters: [Chapter]
    var title: String?
    var author: String?
}

/// A replaceable text index for a bundled EPUB. Reading anchors, annotations and
/// personal imports are kept elsewhere and never passed to this store.
struct ReadingCopy: Sendable {
    private struct Entry: Codable {
        let revision: String
        let text: Publication
    }

    private let location: URL
    private let revision: String

    init?(directory: URL, identifier: String, revision: String) {
        guard directory.isFileURL, !revision.isEmpty, !identifier.isEmpty, identifier.utf8.count < 90,
              identifier.utf8.allSatisfy({ (48...57).contains($0) || (65...90).contains($0) ||
                  (97...122).contains($0) || $0 == 45 || $0 == 95 }) else { return nil }
        location = directory.appendingPathComponent(identifier + ".json")
        self.revision = revision
    }

    var byteCount: Int {
        (try? location.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
    }

    func load() -> Publication? {
        let size = byteCount
        guard (1...16_000_000).contains(size),
              let data = try? Data(contentsOf: location, options: .mappedIfSafe),
              let entry = try? JSONDecoder().decode(Entry.self, from: data),
              entry.revision == revision, !entry.text.chapters.isEmpty else { return nil }
        return entry.text
    }

    func store(_ publication: Publication) throws {
        guard !publication.chapters.isEmpty else { throw CocoaError(.fileReadCorruptFile) }
        let payload = try JSONEncoder().encode(Entry(revision: revision, text: publication))
        guard payload.count <= 16_000_000 else { throw CocoaError(.fileWriteOutOfSpace) }
        try Task.checkCancellation()
        try FileManager.default.createDirectory(at: location.deletingLastPathComponent(), withIntermediateDirectories: true)
        try payload.write(to: location, options: .atomic)
    }

    func remove() throws {
        do { try FileManager.default.removeItem(at: location) }
        catch let error as CocoaError where error.code == .fileNoSuchFile { return }
    }
}
