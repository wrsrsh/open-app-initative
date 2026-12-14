import Foundation

enum DocumentChecks {
    static func run() throws {
        let manager = FileManager.default
        let base = manager.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? manager.removeItem(at: base) }
        try manager.createDirectory(at: base, withIntermediateDirectories: true)
        let input = base.appendingPathComponent("Observations.txt")
        let original = Data("The tide receded by 08:15.".utf8)
        try original.write(to: input)
        let bytes = try MuseDocument.contents(of: input)
        precondition(bytes == original)
        let archive = MuseArchive(folder: base.appendingPathComponent("My notebook"))
        let payload = MuseDelivery(kind: .file, name: input.lastPathComponent, bytes: bytes)
        try archive.saveBytes(payload)
        var work = MuseWorkspace(title: "Cabinet")
        let fileCard = work.store(MuseCard(delivery: payload))
        work.place(fileCard, on: work.root)
        let web = MuseCard(.link, "Field notebook", text: "https://example.org/coast")
        work.store(web)
        work.place(web.id, on: work.root)
        try archive.save(work)

        func reject(_ source: URL, limit: Int = 64_000_000) {
            do {
                _ = try MuseDocument.contents(of: source, limit: limit)
                preconditionFailure("Expected an import error")
            } catch {}
        }
        reject(input, limit: bytes.count - 1)
        try Data().write(to: input)
        reject(input)
        try manager.removeItem(at: input)
        reject(input)
        reject(base)
        let persisted = try archive.load()
        let savedBytes = try Data(contentsOf: archive.file(for: fileCard))
        precondition(persisted == work && savedBytes == original)
        print("Verified local document and URL copies after missing, empty, oversized and directory imports")
    }
}
