import Foundation

@main enum FlightGlanceChecks {
    static func main() throws {
        let now = Date(timeIntervalSince1970: 1797159600)
        for trip in RouteExample.samples(now) {
            let view = trip.glance
            precondition(view.phase(now) == trip.phase(at: now).rawValue)
            precondition(view.progress(now) == trip.portion(now))
            precondition(view.clock(true) == trip.from.time(trip.takeoff, pattern: "HH:mm"))
            precondition(view.clock(false) == trip.to.time(trip.touchdown, pattern: "HH:mm"))
            precondition(FlightGlance.tripID(view.url!) == trip.id)
        }
        let id = UUID()
        for stage in FlightGlance.Demo.allCases {
            let clock = FlightGlance.demoTime(stage, flyingAt: now)
            let snapshot = FlightGlance.example(stage, at: clock, id: id)
            precondition(snapshot.id == id && snapshot.departure == now && snapshot.arrival.timeIntervalSince(now) == 5940)
        }
        var view = FlightGlance.example(.before, at: now, id: id)
        precondition(view.phase(now) == "Scheduled" && view.gate == "F3" && view.fromName.count > 30)
        view = FlightGlance.example(.gate, at: now, id: id)
        precondition(view.phase(now) == "Boarding" && view.gate == "F12")
        view = FlightGlance.example(.flight, at: now, id: id)
        precondition(view.phase(now) == "In Flight" && view.progress(now) > 0.39 && view.progress(now) < 0.4)
        precondition(view.timeline(after: now).contains(view.arrival))
        view = FlightGlance.example(.stale, at: now, id: id)
        precondition(view.stale(now))
        view = FlightGlance.example(.landed, at: now, id: id)
        precondition(view.finished(now) && view.progress(now) == 1 && view.id == id)
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let store = FlightGlance.Storage(folder: folder)
        var trip = RouteExample.samples(now)[0]
        trip.booking = "TEST999"
        trip.note = "Never expose"
        trip.friend = "Demo"
        try store.write(trip.glance)
        precondition(store.load() == trip.glance)
        let raw = try String(contentsOf: store.file, encoding: .utf8)
        for field in ["TEST999", "Never expose", "Demo", "seat", "booking", "friend", "note"] {
            precondition(!raw.contains(field))
        }
        try store.write(nil)
        precondition(store.load() == nil && !FileManager.default.fileExists(atPath: store.file.path))
        precondition(FlightGlance.tripID(URL(string: "https://trip/" + id.uuidString)!) == nil)
        print("Flight glance checks passed")
    }
}
