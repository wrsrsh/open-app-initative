import Foundation

@main enum AircraftAssignmentChecks {
    static func main() throws {
        let catalog = Set(RouteExample.catalog.compactMap { AirframeProfile(model: $0.frame) })
        precondition(catalog == Set(AirframeProfile.allCases))
        precondition(RouteExample.catalog.allSatisfy { AirframeProfile(model: $0.frame) != nil })
        precondition(AirframeProfile(model: " AIRBUS   A321neo ") == .a321)
        precondition(AirframeProfile(model: "B737-800") == .b737)
        precondition(AirframeProfile(model: "Boeing 787-9")?.sweptWing == true)
        precondition(AirframeProfile(model: "Airbus A380")?.deck == .double)
        precondition(AirframeProfile(model: "747")?.deck == .upperNose)
        precondition(AirframeProfile(model: "B777")?.deck == .single)
        for missing in ["", "Not recorded", "EX-777", "Boeing", "7770", "A32", "Unknown 737"] {
            precondition(AirframeProfile(model: missing) == nil)
        }
        for profile in AirframeProfile.allCases {
            precondition((24...39).contains(profile.crown))
            precondition(66 + profile.engineRadius < 91)
        }
        let seed = RouteExample.samples(Date(timeIntervalSince1970: 1_797_159_600))
        var current = seed[0]
        precondition(current.tail == "JA731J")
        precondition(AircraftAssignment(trip: current, library: seed).matches.isEmpty)
        var edited = current
        edited.tail = " EX-777 "
        edited = AircraftAssignment.trackingChange(edited, from: current)
        precondition(edited.tail == "EX-777" && edited.previousTail == "JA731J")
        var sameOperation = edited
        sameOperation.id = UUID()
        sameOperation.friend = "Sam"
        var duplicate = seed[5]
        duplicate.id = UUID()
        duplicate.friend = "Taylor"
        var cancelled = seed[1]
        cancelled.tail = "EX777"
        cancelled.reportedPhase = .cancelled
        let matches = AircraftAssignment(trip: edited, library: seed + [duplicate, sameOperation, cancelled])
        precondition(matches.matches.map(\.id) == [seed[5].id])
        var revision = edited
        revision.tail = "ex 777"
        revision = AircraftAssignment.trackingChange(revision, from: edited)
        precondition(revision.previousTail == "JA731J")
        var cleared = revision
        cleared.tail = ""
        cleared = AircraftAssignment.trackingChange(cleared, from: revision)
        precondition(cleared.previousTail == "EX777")
        precondition(AircraftAssignment(trip: cleared, library: seed).matches.isEmpty)
        let bytes = try JSONEncoder().encode(cleared)
        let restored = try JSONDecoder().decode(Trip.self, from: bytes)
        precondition(restored.previousTail == cleared.previousTail && restored.tail.isEmpty)
        current = AircraftAssignment.trackingChange(current, from: cleared)
        precondition(current.previousTail == "EX777" && current.delay == 0)
        precondition(AircraftAssignment.acceptable("ex-777") && AircraftAssignment.acceptable(""))
        precondition(!AircraftAssignment.acceptable("---") && !AircraftAssignment.acceptable("12?"))
        print("Registration changes, normalization, same-operation suppression and missing tails passed")
    }
}
