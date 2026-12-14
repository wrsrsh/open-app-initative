import Foundation

@main enum AtlasChecks {
    static func main() {
        let now = Date(timeIntervalSince1970: 1_797_159_600)
        let flight = Trip(flight: "JL 2", airline: "Japan Airlines", origin: "HND", destination: "SFO",
                          departure: now, arrival: now + 33000, source: .example)
        let automatic = AtlasStyle.automatic
        precondition(automatic.placement(for: nil, at: now).style == .terrain)
        let upcoming = automatic.placement(for: flight, at: now - 90 * 60)
        precondition(upcoming.style == .satellite && upcoming.focus?.code == "HND")
        precondition(automatic.placement(for: flight, at: now - 91 * 60).style == .globe)
        precondition(automatic.placement(for: flight, at: now).style == .globe)
        precondition(automatic.placement(for: flight, at: now + 34_000).style == .globe)
        var nearby = flight
        nearby.origin = "LAX"
        let hop = automatic.placement(for: nearby, at: now - 91 * 60)
        precondition(hop.style == .satellite && hop.focus == nil)
        nearby.reportedPhase = .cancelled
        precondition(automatic.placement(for: nearby, at: now - 300).style == .terrain)
        for style in AtlasStyle.allCases where style != .automatic {
            let placement = style.placement(for: flight, at: now - 600)
            precondition(placement.style == style && placement.focus == nil)
        }
        let arc = flight.arc
        precondition(arc.point(-1) == WorldPoint(flight.from))
        precondition(arc.point(2) == WorldPoint(flight.to))
        let midpoint = arc.point(0.5)
        precondition(abs(midpoint.lon) > 150 && midpoint.lat > 39)
        precondition(arc.heading(0) > 0 && arc.heading(1) > .pi / 2)
        let segments = arc.flatSegments()
        precondition(segments.count == 2)
        precondition(segments[0].last?.lat == segments[1].first?.lat)
        precondition(segments[0].last?.lon == 180 && segments[1].first?.lon == -180)
        for (a, b) in zip(Airport.list.prefix(200), Airport.list.dropFirst(200)) {
            let path = FlightArc(WorldPoint(a), WorldPoint(b))
            for segment in path.flatSegments() {
                for (p, q) in zip(segment, segment.dropFirst()) {
                    precondition(abs(q.lon - p.lon) <= 180)
                }
            }
            let camera = GlobeProjection(center: path.point(0.5))
            let left = camera.project(WorldPoint(a).vector), right = camera.project(WorldPoint(b).vector)
            precondition(abs(left.x + right.x) < 1e-8 && abs(left.y + right.y) < 1e-8)
            precondition(left.z >= -1e-8 && right.z >= -1e-8)
        }
        let opposite = FlightArc(WorldPoint(0, 0), WorldPoint(0, 180))
        precondition(abs(opposite.point(0.5).lon - 90) < 1e-8)
        let same = FlightArc(WorldPoint(90, 0), WorldPoint(90, 0))
        precondition(same.point(0.5) == same.from && same.heading(0.5).isFinite)
        precondition(WorldPoint(100, -540) == WorldPoint(90, -180))
        let camera = GlobeProjection(center: WorldPoint(0, 0))
        precondition(camera.project(WorldPoint(0, 0).vector).z == 1)
        precondition(camera.project(WorldPoint(0, 179).vector).z < 0)
        precondition(camera.coastline([]).isEmpty)
        precondition(camera.coastline([WorldPoint(0, 150).vector, WorldPoint(0, 170).vector]).isEmpty)
        let ring = [WorldPoint(-20, 80), WorldPoint(-20, 100), WorldPoint(20, 100), WorldPoint(20, 80)]
        let clipped = camera.coastline(ring.map(\.vector))
        precondition(clipped.count > 8 && clipped.first == clipped.last)
        precondition(clipped.allSatisfy { $0.z >= 0 && abs(($0 * $0).sum() - 1) < 1e-8 })
        print("Atlas endpoint, 200 route, hemisphere, rim and date line checks passed.")
    }
}
