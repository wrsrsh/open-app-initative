import Foundation

/// Image blocks resolve inside this library. A document cannot open a file URL,
/// read a different library, or make a network request by including an image.
struct WriterImageReference: Equatable, Sendable {
    let name: String
    let caption: String

    init?(name: String, caption: String = "") {
        guard Self.supported(name) else { return nil }
        self.name = name
        self.caption = caption.components(separatedBy: .newlines).joined(separator: " ")
            .trimmingCharacters(in: .whitespaces)
            .replacingOccurrences(of: "[", with: "(").replacingOccurrences(of: "]", with: ")")
    }

    init?(line: String) {
        var path = line.trimmingCharacters(in: .whitespaces)
        var caption = ""
        if path.hasPrefix("![") {
            guard let marker = path.range(of: "]("), path.last == ")" else { return nil }
            caption = String(path[path.index(path.startIndex, offsetBy: 2)..<marker.lowerBound])
            path = String(path[marker.upperBound...].dropLast())
            guard let decoded = path.removingPercentEncoding else { return nil }
            path = decoded
        } else if !path.hasPrefix("Images/") && !path.hasPrefix("/Images/") {
            // The publisher's bare-filename form is valid without a folder.
            guard !path.contains("/") else { return nil }
        }
        if path.hasPrefix("/Images/") { path.removeFirst() }
        if path.hasPrefix("Images/") { path.removeFirst(7) }
        self.init(name: path, caption: caption)
    }

    private static func supported(_ name: String) -> Bool {
        let ext = (name as NSString).pathExtension.lowercased()
        return ["jpg", "jpeg", "png"].contains(ext) && !name.hasPrefix(".") && name.utf8.count <= 225 &&
            !name.isEmpty && name.first?.isWhitespace == false &&
            name.rangeOfCharacter(from: .controlCharacters) == nil &&
            !name.contains(where: { "/\\:%?#[]()".contains($0) })
    }

    var source: String {
        let path = "Images/" + name
        guard !caption.isEmpty else { return path }
        let encoded = path.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? path
        return "![" + caption + "](" + encoded + ")"
    }

    /// Place the block after the selected paragraph, preserving its contents.
    func edit(in text: String, selection: NSRange) -> WriterTextEdit? {
        guard Range(selection, in: text) != nil else { return nil }
        let string = text as NSString
        let index = NSMaxRange(string.paragraphRange(for: selection))
        let left = string.substring(to: index)
        let before = left.isEmpty || left.hasSuffix("\n\n") ? "" : left.hasSuffix("\n") ? "\n" : "\n\n"
        let right = string.substring(from: index)
        let after = right.hasPrefix("\n") ? "\n" : "\n\n"
        let replacement = before + source + after
        return WriterTextEdit(range: NSRange(location: index, length: 0), original: "", replacement: replacement,
                              before: selection, after: NSRange(location: index + replacement.utf16.count, length: 0))
    }
}

struct WriterImageFolder: Sendable {
    let directory: URL
    static let maxBytes = 16 * 1_024 * 1_024

    enum Issue: LocalizedError {
        case inaccessible, tooLarge, invalid
        var errorDescription: String? {
            switch self {
            case .inaccessible: "This image isn’t available in this library."
            case .tooLarge: "Choose an image smaller than 16 MB."
            case .invalid: "Choose a readable JPEG, PNG or HEIC image."
            }
        }
    }

    init(disk: WriterDisk) {
        directory = disk.url.deletingLastPathComponent().appendingPathComponent("Images", isDirectory: true)
    }

    private func prepare() throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let info = try directory.resourceValues(forKeys: [.isDirectoryKey, .isSymbolicLinkKey])
        guard info.isDirectory == true, info.isSymbolicLink != true else { throw Issue.inaccessible }
    }

    func file(_ reference: WriterImageReference) throws -> URL {
        try prepare()
        let url = directory.appendingPathComponent(reference.name)
        let values = try url.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey, .fileSizeKey])
        guard values.isRegularFile == true, values.isSymbolicLink != true else { throw Issue.inaccessible }
        guard let size = values.fileSize, size > 0, size <= Self.maxBytes else { throw Issue.invalid }
        return url
    }

    func images() throws -> [WriterImageReference] {
        try prepare()
        let names = try FileManager.default.contentsOfDirectory(atPath: directory.path)
        return names.compactMap { name -> WriterImageReference? in
            guard let reference = WriterImageReference(name: name), (try? file(reference)) != nil else { return nil }
            return reference
        }.sorted { lhs, rhs in
            let left = (lhs.name as NSString).deletingPathExtension
            let right = (rhs.name as NSString).deletingPathExtension
            let order = left.localizedStandardCompare(right)
            return order == .orderedSame ? lhs.name < rhs.name : order == .orderedAscending
        }
    }

    /// The image importer has already rendered a bounded, metadata-free JPEG.
    func saveJPEG(_ data: Data, named filename: String) throws -> WriterImageReference {
        guard data.count <= Self.maxBytes else { throw Issue.tooLarge }
        guard data.count > 4, data.starts(with: [0xff, 0xd8]), data.suffix(2).elementsEqual([0xff, 0xd9]) else {
            throw Issue.invalid
        }
        try prepare()
        var stem = ((filename as NSString).lastPathComponent as NSString).deletingPathExtension
        stem = String(stem.filter { $0.isLetter || $0.isNumber || " -_".contains($0) })
            .trimmingCharacters(in: .whitespacesAndNewlines)
        while stem.utf8.count > 178 { stem.removeLast() }
        if stem.isEmpty { stem = "Image" }
        for index in 1...10_000 {
            let suffix = index == 1 ? "" : " \(index)"
            guard let image = WriterImageReference(name: stem + suffix + ".jpg") else { throw Issue.invalid }
            let destination = directory.appendingPathComponent(image.name)
            do {
                try data.write(to: destination, options: .withoutOverwriting)
                return image
            } catch CocoaError.fileWriteFileExists { continue }
        }
        throw Issue.inaccessible
    }
}
