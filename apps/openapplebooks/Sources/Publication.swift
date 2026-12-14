import Foundation
import Compression
import PDFKit
import AVFoundation
import UniformTypeIdentifiers

extension Publication {
    static func read(_ url: URL, progress: Progress? = nil) throws -> Publication {
        let data = try Data(contentsOf: url, options: .mappedIfSafe)
        switch url.pathExtension.lowercased() {
        case "epub": return try EPUBContainer(data: data).publication(progress: progress)
        case "txt", "text", "md":
            guard data.count <= 6_000_000,
                  let string = String(data: data, encoding: .utf8) ?? String(data: data, encoding: .utf16),
                  !string.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { throw BookError.unreadable }
            let parts = string.replacingOccurrences(of: "\r\n", with: "\n").components(separatedBy: "\u{000c}")
            let chapters = parts.enumerated().compactMap { index, text -> Chapter? in
                let body = text.trimmingCharacters(in: .whitespacesAndNewlines)
                return body.isEmpty ? nil : Chapter(title: "Section \(index + 1)", text: body)
            }
            return Publication(chapters: chapters)
        default: throw BookError.unreadable
        }
    }
}

enum BookError: LocalizedError {
    case unreadable, unsupported, protectedBook, tooLarge, missing
    var errorDescription: String? {
        switch self {
        case .unreadable: return "This file couldn’t be read. Check that it contains readable text or audio."
        case .unsupported: return "Choose a text EPUB, plain text, PDF, or a playable audiobook file."
        case .protectedBook: return "Locked documents and protected books can’t be opened here."
        case .tooLarge: return "This file exceeds the reading limits. Try a smaller edition."
        case .missing: return "The original file is unavailable. Try importing it again."
        }
    }
}

/// Reads only the EPUB package and its text spine. Paths stay in memory.
/// No extraction, web requests, scripts, or external entities are involved.
private struct EPUBContainer {
    struct Entry {
        let offset: Int
        let compressed: Int
        let expanded: Int
        let method: Int
        let flags: Int
    }
    let data: Data
    private let files: [String: Entry]

    init(data: Data) throws {
        guard data.count <= 100_000_000 else { throw BookError.tooLarge }
        guard data.count >= 22 else { throw BookError.unreadable }
        guard let end = stride(from: data.count - 22, through: max(data.count - 65_557, 0), by: -1)
            .first(where: { data.le32($0) == 0x06054b50 && $0 + 22 + data.le16($0 + 20) == data.count })
        else { throw BookError.unreadable }
        let count = data.le16(end + 10)
        var offset = data.le32(end + 16)
        guard count > 0, count <= 12_000, data.le16(end + 4) == 0, data.le16(end + 6) == 0,
              offset + data.le32(end + 12) <= end else { throw BookError.unsupported }
        var table = [String: Entry]()
        for _ in 0..<count {
            guard offset + 46 <= end, data.le32(offset) == 0x02014b50 else { throw BookError.unreadable }
            let nameEnd = offset + 46 + data.le16(offset + 28)
            let next = nameEnd + data.le16(offset + 30) + data.le16(offset + 32)
            guard next <= end, let name = String(data: data[(offset + 46)..<nameEnd], encoding: .utf8),
                  !name.isEmpty, table[name] == nil else { throw BookError.unreadable }
            table[name] = Entry(offset: data.le32(offset + 42), compressed: data.le32(offset + 20),
                                expanded: data.le32(offset + 24), method: data.le16(offset + 10),
                                flags: data.le16(offset + 8))
            offset = next
        }
        self.data = data
        files = table
    }

    private func load(_ key: String, budget: inout Int) throws -> Data {
        guard let e = files[key], e.offset + 30 <= data.count,
              data.le32(e.offset) == 0x04034b50 else { throw BookError.unreadable }
        guard e.flags & 1 == 0 else { throw BookError.protectedBook }
        guard e.expanded <= min(8_000_000, budget) else { throw BookError.tooLarge }
        budget -= e.expanded
        let start = e.offset + 30 + data.le16(e.offset + 26) + data.le16(e.offset + 28)
        guard e.compressed > 0, e.expanded > 0, start + e.compressed <= data.count else { throw BookError.unreadable }
        if e.method == 0, e.compressed == e.expanded { return data.subdata(in: start..<(start + e.expanded)) }
        guard e.method == 8 else { throw BookError.unsupported }
        var output = Data(count: e.expanded + 1)
        let length = data.withUnsafeBytes { src -> Int in
            output.withUnsafeMutableBytes { dest -> Int in
                guard let source = src.baseAddress?.assumingMemoryBound(to: UInt8.self),
                      let target = dest.baseAddress?.assumingMemoryBound(to: UInt8.self) else { return 0 }
                return compression_decode_buffer(target, dest.count, source.advanced(by: start), e.compressed, nil, COMPRESSION_ZLIB)
            }
        }
        guard length == e.expanded else { throw BookError.unreadable }
        output.count = length
        return output
    }

    static func cover(at url: URL) -> Data? {
        guard let data = try? Data(contentsOf: url, options: .mappedIfSafe), let zip = try? Self(data: data) else { return nil }
        var budget = 3_000_000
        guard let key = zip.files.keys.sorted().first(where: {
            ["cover.jpg", "cover.jpeg", "cover.png"].contains(($0 as NSString).lastPathComponent.lowercased())
        }) else { return nil }
        return try? zip.load(key, budget: &budget)
    }

    func publication(progress: Progress?) throws -> Publication {
        var budget = 18_000_000
        let container = try EPUBXML.parse(load("META-INF/container.xml", budget: &budget), mode: .container)
        guard let root = container.root else { throw BookError.unreadable }
        let package = try EPUBXML.parse(load(root, budget: &budget), mode: .package)
        guard !package.order.isEmpty, package.order.count <= 2000 else { throw BookError.unsupported }
        let dir = (root as NSString).deletingLastPathComponent
        var chapters = [Chapter]()
        var characters = 0
        progress?.totalUnitCount = Int64(package.order.count)
        for (index, id) in package.order.enumerated() {
            defer { progress?.completedUnitCount = Int64(index + 1) }
            if Task.isCancelled { throw CancellationError() }
            guard let href = package.paths[id], let fragment = href.split(separator: "#").first else { continue }
            let file = String(fragment).removingPercentEncoding ?? String(fragment)
            let key = (("/" + dir + "/" + file) as NSString).standardizingPath.dropFirst()
            let name = (file as NSString).deletingPathExtension
            let slug = (name as NSString).lastPathComponent.lowercased()
            guard !["cover", "titlepage", "imprint", "toc", "copyright-page", "colophon", "uncopyright"].contains(slug)
            else { continue }
            let chapter = try EPUBXML.parse(load(String(key), budget: &budget), mode: .chapter)
            let body = chapter.body.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !body.isEmpty else { continue }
            characters += body.utf16.count
            guard characters <= 6_000_000 else { throw BookError.tooLarge }
            let label = [chapter.heading, chapter.title].compactMap { $0 }.first(where: { !$0.isEmpty })
            let title = (label ?? "Chapter \(chapters.count + 1)").prefix(180)
            chapters.append(Chapter(title: String(title), text: body))
        }
        guard !chapters.isEmpty else { throw BookError.unreadable }
        return Publication(chapters: chapters, title: package.title, author: package.author)
    }
}

private extension Data {
    func le16(_ i: Int) -> Int { Int(self[i]) | (Int(self[i + 1]) << 8) }
    func le32(_ i: Int) -> Int { le16(i) | (le16(i + 2) << 16) }
}

private final class EPUBXML: NSObject, XMLParserDelegate {
    enum Mode { case container, package, chapter }
    let mode: Mode
    var root: String?
    var title: String?
    var author: String?
    var heading: String?
    var order = [String]()
    var paths = [String: String]()
    var body = ""
    private var field: String?
    private var buffer = ""
    private var inBody = false
    private var ignoreDepth = 0
    private var written = 0

    init(_ mode: Mode) { self.mode = mode }

    static func parse(_ data: Data, mode: Mode) throws -> EPUBXML {
        guard data.range(of: Data("<!ENTITY".utf8)) == nil else { throw BookError.unsupported }
        let parser = XMLParser(data: data)
        let xml = EPUBXML(mode)
        parser.shouldResolveExternalEntities = false
        parser.externalEntityResolvingPolicy = .never
        parser.delegate = xml
        guard parser.parse() else { throw BookError.unreadable }
        return xml
    }

    func parser(_ parser: XMLParser, didStartElement name: String, namespaceURI: String?, qualifiedName: String?,
                attributes attrs: [String: String]) {
        let tag = String(name.split(separator: ":").last ?? "")
        if ignoreDepth > 0 { ignoreDepth += 1; return }
        if ["style", "script", "nav"].contains(tag) { ignoreDepth = 1; return }
        switch mode {
        case .container:
            if tag == "rootfile", root == nil { root = attrs["full-path"] }
        case .package:
            if tag == "item", let id = attrs["id"], let link = attrs["href"],
               ["application/xhtml+xml", "text/html"].contains(attrs["media-type"] ?? "") { paths[id] = link }
            if tag == "itemref", let id = attrs["idref"], attrs["linear"] != "no" { order.append(id) }
            if tag == "title" || tag == "creator" { field = tag; buffer = "" }
        case .chapter:
            if tag == "body" { inBody = true }
            if tag == "title" || (["h1", "h2", "h3"].contains(tag) && heading == nil && field == nil) {
                field = tag; buffer = ""
            }
            if ["p", "br", "li", "h1", "h2", "h3", "blockquote"].contains(tag), !body.isEmpty, !body.hasSuffix("\n") {
                body.append("\n")
            }
        }
    }

    func parser(_ parser: XMLParser, foundCharacters string: String) {
        guard ignoreDepth == 0 else { return }
        written += string.utf16.count
        guard written < 8_000_000 else { parser.abortParsing(); return }
        if field != nil { buffer += string; return }
        guard inBody else { return }
        if string.contains("\n") || string.contains("\t") {
            let clean = string.split(whereSeparator: \.isWhitespace).joined(separator: " ")
            if !clean.isEmpty {
                if !body.isEmpty && !body.hasSuffix("\n") && !body.hasSuffix(" ") { body.append(" ") }
                body += clean
                if string.last?.isWhitespace == true { body.append(" ") }
            }
        } else { body += string }
    }

    func parser(_ parser: XMLParser, didEndElement name: String, namespaceURI: String?, qualifiedName: String?) {
        if ignoreDepth > 0 { ignoreDepth -= 1; return }
        let tag = String(name.split(separator: ":").last ?? "")
        if tag == "body" { inBody = false }
        if tag == field {
            let text = buffer.split(whereSeparator: \.isWhitespace).joined(separator: " ")
            switch tag {
            case "title": if title == nil { title = text }
            case "creator": if author == nil { author = text }
            default: heading = text
            }
            buffer = ""
            field = nil
        }
        if ["p", "li", "h1", "h2", "h3"].contains(tag), !body.hasSuffix("\n"), !body.isEmpty { body += "\n" }
    }
}

enum PublicationImporter {
    static var types: [UTType] { [.epub, .plainText, .pdf, .audio] }

    static func copy(_ source: URL) throws -> Book {
        let scoped = source.startAccessingSecurityScopedResource()
        defer { if scoped { source.stopAccessingSecurityScopedResource() } }
        let values = try source.resourceValues(forKeys: [.fileSizeKey, .contentTypeKey, .isRegularFileKey])
        guard values.isRegularFile == true else { throw BookError.unsupported }
        let ext = source.pathExtension.lowercased()
        let kind: Book.Kind
        var name = source.deletingPathExtension().lastPathComponent
        var author = "Imported"
        if values.contentType?.conforms(to: .audio) == true {
            kind = .audio
            guard (values.fileSize ?? 0) <= 1_000_000_000 else { throw BookError.tooLarge }
            guard let player = try? AVAudioPlayer(contentsOf: source), player.duration > 0 else { throw BookError.unreadable }
        } else if ext == "pdf" {
            kind = .pdf
            guard (values.fileSize ?? 0) <= 250_000_000 else { throw BookError.tooLarge }
            guard let document = PDFDocument(url: source) else { throw BookError.unreadable }
            guard !document.isLocked else { throw BookError.protectedBook }
            guard document.pageCount > 0 else { throw BookError.unreadable }
            if let title = document.documentAttributes?[PDFDocumentAttribute.titleAttribute] as? String, !title.isEmpty { name = title }
            if let creator = document.documentAttributes?[PDFDocumentAttribute.authorAttribute] as? String { author = creator }
        } else {
            kind = .ebook
            guard (values.fileSize ?? 0) <= 100_000_000 else { throw BookError.tooLarge }
            let document = try Publication.read(source)
            if let title = document.title, !title.isEmpty { name = title }
            if let creator = document.author, !creator.isEmpty { author = creator }
        }
        let id = UUID().uuidString
        let book = Book(id, String(name.prefix(200)), String(author.prefix(160)), "Imported", nil, 0x5B6388,
                        "A local copy of your \(ext.uppercased()) file.", kind: kind, imported: ext)
        guard let destination = book.url else { throw BookError.missing }
        try FileManager.default.createDirectory(at: destination.deletingLastPathComponent(), withIntermediateDirectories: true)
        try FileManager.default.copyItem(at: source, to: destination)
        return book
    }

    #if DEBUG
    /// Exercise the real importer without granting the test access to a personal file provider.
    /// Delete the renamed source before the first library view or playback can use it.
    static func localRecordingFixture() throws -> Book {
        guard Bookshelf.isStudying,
              let bundled = Bundle.main.url(forResource: "dover", withExtension: "m4a") else { throw BookError.missing }
        let files = FileManager.default
        let folder = files.temporaryDirectory.appending(path: UUID().uuidString)
        try files.createDirectory(at: folder, withIntermediateDirectories: false)
        defer { try? files.removeItem(at: folder) }
        let original = folder.appending(path: "Dover Beach — An Evening Reading.m4a")
        try files.copyItem(at: bundled, to: original)
        let recording = try copy(original)
        try files.removeItem(at: original)
        return recording
    }
    #endif

    static func cover(_ url: URL) -> Data? { EPUBContainer.cover(at: url) }
}
