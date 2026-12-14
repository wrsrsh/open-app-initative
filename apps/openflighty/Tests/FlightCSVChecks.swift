import Foundation

@main enum FlightCSVChecks {
    static func main() throws {
        let now = Date(timeIntervalSince1970: 1797159600)
        let all = RouteExample.samples(now) + [FlightCSV.example(at: now)]
        let (url, check) = try FlightCSV.prepare(all, personal: true)
        defer { try? FileManager.default.removeItem(at: url) }
        precondition(check.rows.count == 15 && check.duplicates == 15)
        let data = try Data(contentsOf: url)
        let csv = String(decoding: data, as: UTF8.self)
        precondition(csv.contains("\"Café, \"\"Atlas\"\"\nExpress\"") && csv.contains("\"'=1+1\""))
        precondition(!csv.contains("EXAMPLE-CODE") && !csv.contains("EXAMPLE-NOTE"))
        let empty = try FlightCSV.scan(data, library: [])
        let last = empty.newTrips.last!
        precondition(last.airline == all.last!.airline && last.friend == "Zoë" && last.aircraft == "=1+1")
        precondition(last.seat == "12A" && last.cabin == "Business" && last.departure == all.last!.departure)
        precondition(last.note.isEmpty && last.booking.isEmpty)
        let safe = try FlightCSV.scan(FlightCSV.encode(all, personal: false), library: [])
        precondition(safe.rows.count == 12 && safe.newTrips.allSatisfy { !$0.isFriend && $0.seat.isEmpty && $0.cabin.isEmpty })
        for formula in ["   =1", "+123", "-2", "@foo", "\tvalue", "\rdata", "'=9", "'plain", "\nhello"] {
            var one = last
            one.aircraft = formula
            let scan = try FlightCSV.scan(FlightCSV.encode([one], personal: true), library: [])
            precondition(scan.rows[0][8].hasPrefix("'") && scan.newTrips[0].aircraft == formula)
        }
        for invalid in ["Wrong,header", csv + "\"broken", csv + "AB,CD", csv.replacingOccurrences(of: "\"JFK\"", with: "\"ZZ!\"")] {
            do { _ = try FlightCSV.scan(Data(invalid.utf8), library: []); preconditionFailure() } catch {}
        }
        let duplicate = try FlightCSV.scan(FlightCSV.encode([last, last], personal: true), library: [])
        precondition(duplicate.duplicates == 1 && duplicate.newTrips.count == 1)
        print("CSV privacy and round-trip checks passed")
    }
}
