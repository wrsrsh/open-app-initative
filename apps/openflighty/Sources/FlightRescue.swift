import Foundation

/// Inspect individual rows without discarding valid flights because another
/// record is malformed. This never rewrites the file being inspected.
struct FlightRescue {
    private struct Rows: Decodable {
        struct Record: Decodable {
            let flight: Trip?
            init(from decoder: Decoder) throws {
                flight = try? Trip(from: decoder)
            }
        }
        var trips: [Record]
    }
    let original: Data?
    let recovered: [Trip]
    let rejected: Int?

    init(bytes: Data?) {
        original = bytes
        guard let bytes, let rows = try? JSONDecoder().decode(Rows.self, from: bytes) else {
            recovered = []
            rejected = nil
            return
        }
        var ids = Set<UUID>()
        var keys = Set<String>()
        var good = [Trip]()
        for row in rows.trips {
            guard let flight = row.flight, flight.isValid,
                  !flight.flight.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                  !ids.contains(flight.id), !keys.contains(flight.flightKey) else { continue }
            ids.insert(flight.id)
            keys.insert(flight.flightKey)
            good.append(flight)
        }
        recovered = good
        rejected = rows.trips.count - good.count
    }

    static func valid(_ trips: [Trip]) -> Bool {
        var ids = Set<UUID>()
        var keys = Set<String>()
        return trips.allSatisfy { flight in
            flight.isValid && !flight.flight.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
            ids.insert(flight.id).inserted && keys.insert(flight.flightKey).inserted
        }
    }

    /// A dedicated folder per archive keeps study resets isolated from the
    /// personal library, even when both use Application Support.
    static func directory(for store: URL) -> URL {
        store.deletingPathExtension().appendingPathExtension("recovery")
    }

    static func copies(for store: URL) throws -> [URL] {
        let directory = directory(for: store)
        guard FileManager.default.fileExists(atPath: directory.path) else { return [] }
        return try FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)
            .filter { $0.lastPathComponent.hasPrefix("Original-") && $0.pathExtension == "json" }
            .sorted { $0.lastPathComponent > $1.lastPathComponent }
    }

    static func removeCopies(for store: URL) throws {
        for url in try copies(for: store) { try FileManager.default.removeItem(at: url) }
    }

    enum Failure: LocalizedError {
        case changed, unavailable
        var errorDescription: String? {
            switch self {
            case .changed: "The original file changed. Retry opening it before recovering."
            case .unavailable: "The original file is unavailable. Unlock your device and try again."
            }
        }
    }

    /// Called only after the traveler chooses a replacement. Keep the exact
    /// damaged bytes before installing the independently encoded replacement.
    @discardableResult
    func replace(_ store: URL, with replacement: Data) throws -> URL {
        guard let original else { throw Failure.unavailable }
        guard try Data(contentsOf: store) == original else { throw Failure.changed }
        let directory = Self.directory(for: store)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let unique = String(Int64(Date().timeIntervalSince1970)) + "-" + UUID().uuidString
        let saved = directory.appendingPathComponent("Original-" + unique + ".json")
        try original.write(to: saved, options: [.atomic, .completeFileProtection])
        guard try Data(contentsOf: saved) == original, try Data(contentsOf: store) == original else {
            throw Failure.changed
        }
        try replacement.write(to: store, options: [.atomic, .completeFileProtection])
        return saved
    }
}
