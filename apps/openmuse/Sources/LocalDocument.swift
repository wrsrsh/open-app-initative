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
