import Foundation

/// A per-item file avoids races between the host app and two simultaneous shares.
/// The host acknowledges a delivery only after both its content and index are durable.
struct MuseDelivery: Codable, Identifiable, Equatable {
    enum Kind: String, Codable { case text, link, image, pdf, audio, file }
    let id: UUID
    var kind: Kind
    var name: String
    var text: String
    var type: String
    var bytes: Data?
    var created: Date

    init(kind: Kind, name: String, text: String = "", type: String = "public.plain-text", bytes: Data? = nil) {
        self.id = UUID()
        self.kind = kind
        self.name = name
        self.text = text
        self.type = type
        self.bytes = bytes
        self.created = Date()
    }
}

struct MuseShareQueue {
    let folder: URL
    static let group = "group.org.openapps.OpenMuse"

    #if os(iOS)
    static var shared: MuseShareQueue? {
        guard let root = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier:group) else { return nil }
        return MuseShareQueue(folder:root.appendingPathComponent("Incoming",isDirectory:true))
    }
    #endif

    private func url(_ id: UUID) -> URL { folder.appendingPathComponent(id.uuidString + ".delivery") }

    func enqueue(_ item: MuseDelivery) throws {
        try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true)
        let encoder = PropertyListEncoder()
        encoder.outputFormat = .binary
        try encoder.encode(item).write(to:url(item.id),options:.atomic)
    }

    func pending() throws -> [URL] {
        if !FileManager.default.fileExists(atPath:folder.path) { return [] }
        let urls = try FileManager.default.contentsOfDirectory(at:folder,includingPropertiesForKeys:[.creationDateKey])
        return urls.filter { $0.pathExtension == "delivery" }.sorted {
            let first = try? $0.resourceValues(forKeys:[.creationDateKey]).creationDate
            let next = try? $1.resourceValues(forKeys:[.creationDateKey]).creationDate
            return (first ?? .distantPast) < (next ?? .distantPast)
        }
    }

    func read(_ file: URL) throws -> MuseDelivery {
        let result = try PropertyListDecoder().decode(MuseDelivery.self,from:Data(contentsOf:file))
        guard result.id.uuidString == file.deletingPathExtension().lastPathComponent else {
            throw CocoaError(.fileReadCorruptFile)
        }
        return result
    }

    func acknowledge(_ id: UUID) throws { try FileManager.default.removeItem(at:url(id)) }
}
