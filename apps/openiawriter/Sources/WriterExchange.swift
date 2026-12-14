import Foundation

/// Copies have their own lifecycle in Files, separate from the editable library.
struct WriterExchange {
    let folder: URL
    static let sampleName = "Café.md"
    static let sample = """
    # Café ☕️

    Crème brûlée · **olá** · _été_ · 東京

    - [ ] Sketch the facade 🎨
    """

    struct Item: Identifiable {
        let url: URL
        let size: Int
        let modified: Date
        var id: URL { url }
        var name: String { url.lastPathComponent }
    }

    struct Copy: Identifiable {
        let name: String
        let text: String
        var id: String { name }
    }

    enum Issue: LocalizedError {
        case notText, unavailable, notPDF
        var errorDescription: String? {
            switch self {
            case .notText: "Choose a UTF-8 Markdown or plain text file."
            case .notPDF: "The PDF is incomplete. Generate a new copy and try again."
            case .unavailable: "This file isn’t available. Refresh the folder and try again."
            }
        }
    }

    static func make(disk: WriterDisk, sample: Bool) throws -> WriterExchange {
        let base: URL
        if sample { base = disk.url.deletingLastPathComponent() }
        else {
            base = try FileManager.default.url(for: .documentDirectory, in: .userDomainMask,
                                               appropriateFor: nil, create: true)
        }
        let output = WriterExchange(folder: base.appendingPathComponent("Exports", isDirectory: true))
        let initial = !FileManager.default.fileExists(atPath: output.folder.path)
        try output.ensureDirectory()
        if sample && initial { _ = try output.save(name: sampleName, text: Self.sample) }
        return output
    }

    private func ensureDirectory() throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        guard try folder.resourceValues(forKeys: [.isSymbolicLinkKey]).isSymbolicLink != true else {
            throw Issue.unavailable
        }
    }

    func items() throws -> [Item] {
        try contents(["md", "markdown", "txt", "text"])
    }

    func printCopies() throws -> [Item] { try contents(["pdf"]) }

    private func contents(_ extensions: Set<String>) throws -> [Item] {
        try ensureDirectory()
        let keys: Set<URLResourceKey> = [.isRegularFileKey, .isSymbolicLinkKey, .fileSizeKey, .contentModificationDateKey]
        return try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: Array(keys),
                                                            options: .skipsHiddenFiles)
            .compactMap { url -> Item? in
                guard extensions.contains(url.pathExtension.lowercased()),
                      let values = try? url.resourceValues(forKeys: keys),
                      values.isRegularFile == true, values.isSymbolicLink != true else { return nil }
                return .init(url: url, size: values.fileSize ?? 0, modified: values.contentModificationDate ?? .distantPast)
            }
            .sorted { $0.modified == $1.modified ? $0.name > $1.name : $0.modified > $1.modified }
    }

    static func read(_ url: URL) throws -> Copy {
        guard url.isFileURL else { throw Issue.unavailable }
        let props = try url.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey])
        guard props.isRegularFile == true, props.isSymbolicLink != true else { throw Issue.unavailable }
        let data = try Data(contentsOf: url)
        guard let text = String(data: data, encoding: .utf8), !text.contains("\0") else { throw Issue.notText }
        return .init(name: url.lastPathComponent, text: text)
    }

    func save(name: String, text: String) throws -> URL {
        try write(name: name, data: Data(text.utf8))
    }

    func savePDF(name: String, data: Data) throws -> URL {
        guard data.starts(with: "%PDF-".utf8),
              data.suffix(1024).range(of: Data("%%EOF".utf8)) != nil else { throw Issue.notPDF }
        return try write(name: name, data: data, fileExtension: "pdf")
    }

    private func write(name: String, data: Data, fileExtension: String? = nil) throws -> URL {
        try ensureDirectory()
        let normalized = WriterLibrary().uniqueName(name, in: nil)
        var stem = (normalized as NSString).deletingPathExtension
        if stem.hasPrefix(".") { stem = "Document " + stem }
        let ext = fileExtension ?? (normalized as NSString).pathExtension.lowercased()
        while stem.utf8.count > 205 { stem.removeLast() }
        var attempt = 1
        while true {
            let suffix = attempt == 1 ? "" : " \(attempt)"
            let destination = folder.appendingPathComponent(stem + suffix + "." + ext)
            do {
                try data.write(to: destination, options: .withoutOverwriting)
                return destination
            } catch CocoaError.fileWriteFileExists { attempt += 1 }
        }
    }
}
