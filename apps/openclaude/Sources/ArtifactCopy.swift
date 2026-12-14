import Foundation

struct ArtifactCopy: Identifiable, Hashable, Sendable {
    let name: String
    let modified: Date
    let bytes: Int
    var id: String { name }
}

extension ChatDisk {
    private func exportRoot() throws -> URL {
        let folder = url.deletingLastPathComponent().appendingPathComponent("Exports", isDirectory: true)
        let manager = FileManager.default
        if !manager.fileExists(atPath: folder.path) {
            try manager.createDirectory(at: folder, withIntermediateDirectories: true)
        }
        let values = try folder.resourceValues(forKeys: [.isDirectoryKey, .isSymbolicLinkKey])
        guard values.isDirectory == true, values.isSymbolicLink != true else { throw ChatError.missing }
        return folder
    }

    private func exportURL(_ name: String) throws -> URL {
        guard !name.isEmpty, !name.hasPrefix("."), !name.contains("/"),
              !name.contains("\\"), !name.contains("\0") else { throw ChatError.missing }
        let file = try exportRoot().appendingPathComponent(name)
        let values = try file.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey])
        guard values.isRegularFile == true, values.isSymbolicLink != true else { throw ChatError.missing }
        return file
    }

    func saveCopy(title: String, text: String) throws -> String {
        guard !text.trimmed.isEmpty else { throw ChatError.format }
        let suffix: String
        switch title {
        case "List · python": suffix = "py"
        case "List · swift": suffix = "swift"
        case "List · json": suffix = "json"
        default: suffix = "md"
        }
        let raw = title.split { !($0.isLetter || $0.isNumber || $0 == "-") }.joined(separator: " ")
        var base = ""
        for letter in raw {
            if base.utf8.count + letter.utf8.count > 128 { break }
            base.append(letter)
        }
        if base.isEmpty { base = "Artifact" }
        let root = try exportRoot()
        let data = Data(text.utf8)
        var index = 1
        while true {
            let name = base + (index == 1 ? "" : " \(index)") + "." + suffix
            let target = root.appendingPathComponent(name)
            do {
                #if os(iOS)
                try data.write(to: target, options: [.withoutOverwriting, .completeFileProtection])
                #else
                try data.write(to: target, options: .withoutOverwriting)
                #endif
                return name
            } catch let error as CocoaError where error.code == .fileWriteFileExists {
                index += 1
            }
        }
    }

    func listCopies() throws -> [ArtifactCopy] {
        let keys: Set<URLResourceKey> = [.isRegularFileKey, .isSymbolicLinkKey, .contentModificationDateKey, .fileSizeKey]
        let files = try FileManager.default.contentsOfDirectory(at: exportRoot(), includingPropertiesForKeys: Array(keys),
                                                               options: .skipsHiddenFiles)
        return try files.compactMap { file -> ArtifactCopy? in
            let values = try file.resourceValues(forKeys: keys)
            guard values.isRegularFile == true, values.isSymbolicLink != true else { return nil }
            return ArtifactCopy(name: file.lastPathComponent, modified: values.contentModificationDate ?? .distantPast,
                                bytes: values.fileSize ?? 0)
        }.sorted { a, b in
            a.modified == b.modified ? a.name < b.name : a.modified > b.modified
        }
    }

    func readCopy(_ name: String) throws -> String {
        try String(contentsOf: exportURL(name), encoding: .utf8)
    }

    func deleteCopy(_ name: String) throws {
        try FileManager.default.removeItem(at: exportURL(name))
    }
}
