import Foundation

@main enum FlightRescueChecks {
    struct Archive: Codable { let trips: [Trip] }
    static func main() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let store = root.appendingPathComponent("Flights.json")
        let study = root.appendingPathComponent("FlightStudy.json")
        let seed = RouteExample.samples(Date(timeIntervalSince1970: 1_797_159_600))
        let good = seed[0]
        var bad = seed[1]
        bad.destination = "XXXX"
        var repeated = good
        repeated.id = UUID()
        repeated.flight = "jl2"
        var wrongID = seed[2]
        wrongID.id = good.id
        let rows = [good, bad, repeated, wrongID, seed[3]]
        let original = try JSONEncoder().encode(Archive(trips: rows))
        let recovery = FlightRescue(bytes: original)
        precondition(!FlightRescue.valid(rows) && FlightRescue.valid(seed))
        precondition(recovery.recovered == [good, seed[3]] && recovery.rejected == 3)
        let truncated = Data(original.prefix(16))
        precondition(FlightRescue(bytes: truncated).rejected == nil)
        let sample = try JSONEncoder().encode(good)
        let malformedRow = Data("{\"trips\":[".utf8) + sample + Data(",{\"broken\":true}]}".utf8)
        precondition(FlightRescue(bytes: malformedRow).recovered == [good])
        try original.write(to: store)
        try original.write(to: study)
        let verified = try JSONEncoder().encode(Archive(trips: recovery.recovered))
        let personalCopy = try recovery.replace(store, with: verified)
        let studyCopy = try recovery.replace(study, with: verified)
        let preserved = try Data(contentsOf: personalCopy)
        let reopened = try JSONDecoder().decode(Archive.self, from: Data(contentsOf: store))
        precondition(preserved == original && reopened.trips == recovery.recovered)
        do { try recovery.replace(store, with: truncated); preconditionFailure("Stale replacement accepted") }
        catch FlightRescue.Failure.changed {}
        do { try FlightRescue(bytes: nil).replace(store, with: truncated); preconditionFailure("Unreadable file replaced") }
        catch FlightRescue.Failure.unavailable {}
        try FlightRescue.removeCopies(for: study)
        precondition(!FileManager.default.fileExists(atPath: studyCopy.path))
        let copies = try FlightRescue.copies(for: store)
        precondition(copies == [personalCopy])
        let final = try Data(contentsOf: store)
        precondition(final == verified)
        try FlightRescue.removeCopies(for: store)
        precondition(!FileManager.default.fileExists(atPath: personalCopy.path))
        print("Flight rescue validation, partial recovery, preservation and isolated resets passed")
    }
}
