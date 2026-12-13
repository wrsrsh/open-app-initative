import CryptoKit
import Foundation

/// The player ships its own tracks. Validate each distinct asset before adding to Downloads.
enum AudioIntegrity {
    static func verified(_ names: Set<String>) async -> Bool {
        guard !names.isEmpty else { return false }
        return await Task.detached(priority: .userInitiated) {
            guard let manifest = Bundle.main.url(forResource: "AudioIntegrity", withExtension: "json"),
                  let data = try? Data(contentsOf: manifest),
                  let hashes = try? JSONDecoder().decode([String: String].self, from: data) else { return false }
            for file in names {
                guard let expected = hashes[file],
                      let url = Bundle.main.url(forResource: file, withExtension: "m4a"),
                      let bytes = try? Data(contentsOf: url, options: .mappedIfSafe) else { return false }
                let value = SHA256.hash(data: bytes).map { String(format: "%02x", $0) }.joined()
                if value != expected { return false }
            }
            return true
        }.value
    }
}
