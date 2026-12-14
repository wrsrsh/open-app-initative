import Foundation

enum FlightCSV {
    static let columns = ["Flight", "Airline", "From", "To", "DepartureUTC", "ArrivalUTC",
                          "Seat", "Cabin", "Aircraft", "Friend", "Source"]
    static let maxBytes = 8 * 1024 * 1024

    enum Problem: LocalizedError {
        case format, tooLarge, row(Int), changed
        var errorDescription: String? {
            switch self {
            case .format: "Use a UTF-8 OpenFlighty CSV with the original header and quoted fields."
            case .tooLarge: "Choose a CSV under 8 MB with at most 10,000 flights."
            case .row(let number): "Check flight, airport codes and UTC times on record \(number). No flights were imported."
            case .changed: "The file could not be verified. Please try the export again."
            }
        }
    }

    struct Scan: Sendable {
        let rows: [[String]]
        let newTrips: [Trip]
        var duplicates: Int { rows.count - newTrips.count }
    }

    private static func needsGuard(_ value: String) -> Bool {
        if value.first == "'" || value.first == "\t" || value.first?.isNewline == true { return true }
        let visible = value.drop(while: { $0.isWhitespace || $0 == "\u{feff}" })
        return visible.first.map { "=+-@".contains($0) } == true
    }

    private static func quote(_ value: String) -> String {
        let prefix = needsGuard(value) ? "'" : ""
        return "\"" + prefix + value.replacingOccurrences(of: "\"", with: "\"\"") + "\""
    }

    private static func restore(_ text: String) -> String {
        if text.first == "'" {
            let unescaped = String(text.dropFirst())
            if needsGuard(unescaped) { return unescaped }
        }
        return text
    }

    static func encode(_ trips: [Trip], personal: Bool) throws -> Data {
        let iso = ISO8601DateFormatter()
        let visible = trips.filter { personal || !$0.isFriend }
        guard visible.count <= 10000 else { throw Problem.tooLarge }
        var csv = columns.joined(separator: ",") + "\r\n"
        for trip in visible {
            let fields = [trip.flight, trip.airline, trip.origin, trip.destination, iso.string(from: trip.departure),
                          iso.string(from: trip.arrival), personal ? trip.seat : "", personal ? trip.cabin : "",
                          trip.aircraft, personal ? trip.friend : "", trip.source.rawValue]
            csv += fields.map(quote).joined(separator: ",") + "\r\n"
            guard csv.utf8.count <= maxBytes else { throw Problem.tooLarge }
        }
        return Data(csv.utf8)
    }

    static func scan(_ data: Data, library: [Trip]) throws -> Scan {
        guard data.count <= maxBytes else { throw Problem.tooLarge }
        guard var source = String(data: data, encoding: .utf8), !source.contains("\0") else { throw Problem.format }
        if source.hasPrefix("\u{feff}") { source.removeFirst() }
        let records = try split(source)
        guard records.first == columns else { throw Problem.format }
        let iso = ISO8601DateFormatter()
        var seen = Set(library.map(\.flightKey))
        var proposed: [Trip] = []
        var rows: [[String]] = []
        for (index, row) in records.dropFirst().enumerated() {
            guard row.count == columns.count else { throw Problem.row(index + 2) }
            let parts = row.map(restore)
            guard !parts[0].trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                  let start = iso.date(from: parts[4]), let end = iso.date(from: parts[5]),
                  let source = Origin(rawValue: parts[10]) else { throw Problem.row(index + 2) }
            var item = Trip(flight: parts[0], airline: parts[1], origin: parts[2], destination: parts[3],
                            departure: start, arrival: end, source: source == .example ? .example : .manual)
            guard item.isValid else { throw Problem.row(index + 2) }
            item.seat = parts[6]
            item.cabin = parts[7]
            item.aircraft = parts[8]
            item.friend = parts[9]
            rows.append(row)
            if seen.insert(item.flightKey).inserted { proposed.append(item) }
        }
        return Scan(rows: rows, newTrips: proposed)
    }

    /// Handle comma, quote escapes and embedded line breaks in a single pass.
    private static func split(_ input: String) throws -> [[String]] {
        var result: [[String]] = []
        var fields: [String] = []
        var token = ""
        var quoted = false
        var closed = false
        func field() throws {
            guard fields.count < columns.count else { throw Problem.format }
            fields.append(token)
            token = ""
            closed = false
        }
        func line() throws {
            try field()
            result.append(fields)
            fields.removeAll(keepingCapacity: true)
            guard result.count <= 10001 else { throw Problem.tooLarge }
        }
        for character in input {
            if quoted {
                if character == "\"" { quoted = false; closed = true }
                else { token.append(character) }
            } else if character == "\"" {
                if closed { token.append(character); closed = false }
                else if !token.isEmpty { throw Problem.format }
                quoted = true
            } else if character == "," {
                try field()
            } else if character.isNewline {
                try line()
            } else {
                guard !closed else { throw Problem.format }
                token.append(character)
            }
        }
        guard !quoted else { throw Problem.format }
        if closed || !fields.isEmpty || !token.isEmpty { try line() }
        return result
    }

    static func prepare(_ trips: [Trip], personal: Bool) throws -> (file: URL, scan: Scan) {
        let bytes = try encode(trips, personal: personal)
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("OpenFlighty-\(UUID().uuidString).csv")
        do {
            #if os(iOS)
            try bytes.write(to: file, options: [.atomic, .completeFileProtection])
            #else
            try bytes.write(to: file, options: .atomic)
            #endif
            let reopened = try Data(contentsOf: file)
            guard bytes == reopened else { throw Problem.changed }
            let scan = try scan(reopened, library: trips)
            guard scan.newTrips.isEmpty && scan.rows.count == trips.filter({ personal || !$0.isFriend }).count else {
                throw Problem.changed
            }
            return (file, scan)
        } catch {
            try? FileManager.default.removeItem(at: file)
            throw error
        }
    }

    static func example(at now: Date) -> Trip {
        var sample = RouteExample.catalog[3].trip(now.addingTimeInterval(-900000))
        sample.airline = "Café, \"Atlas\"\nExpress"
        sample.aircraft = "=1+1"
        sample.seat = "12A"
        sample.friend = "Zoë"
        sample.cabin = "Business"
        sample.booking = "EXAMPLE-CODE"
        sample.note = "EXAMPLE-NOTE"
        return sample
    }
}
