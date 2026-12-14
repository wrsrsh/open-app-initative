import Foundation

@main enum AtlasChecks {
    static func checkFraming(_ arc: FlightArc, size: CGSize) -> CGFloat {
        let frame = GlobeRouteFit(arc: arc, size: size)
        let camera = GlobeProjection(center: frame.reference)
        func point(_ location: WorldPoint) -> CGPoint {
            let projected = camera.project(location.vector)
            precondition(projected.z >= -1e-8)
            let x = frame.center.x + projected.x * frame.radius
            let y = frame.center.y + projected.y * frame.radius
            precondition(x >= 35 && x <= size.width - 86)
            precondition(y >= 50 && y < size.height - 45)
            return CGPoint(x: x, y: y)
        }
        let a = point(arc.from), b = point(arc.to)
        let ta = GlobeRouteFit.caption(for: a, other: b, in: size)
        let tb = GlobeRouteFit.caption(for: b, other: a, in: size)
        for caption in [ta, tb] {
            precondition(caption.x >= 72 && caption.x <= size.width - 72)
            precondition(caption.y >= 25 && caption.y <= size.height - 25)
            let top = min(61, size.height - 150)
            if (top - 16...top + 148).contains(caption.y) {
                precondition(caption.x + 72 <= size.width - 64)
            }
        }
        precondition(abs(ta.x - tb.x) >= 144 || abs(ta.y - tb.y) >= 26)
        return frame.center.y - frame.radius
    }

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
        let complete = automatic.placement(for: flight, at: now - 300, framing: .route)
        precondition(complete.style == .globe && complete.focus == nil)
        for style in AtlasStyle.allCases {
            let origin = style.placement(for: flight, at: now, framing: .departure)
            let destination = style.placement(for: flight, at: now, framing: .arrival)
            let local: AtlasStyle = [.globe, .automatic].contains(style) ? .satellite : style
            precondition(origin.style == local && origin.focus?.code == "HND")
            precondition(destination.style == local && destination.focus?.code == "SFO")
            let standard = style.placement(for: flight, at: now, framing: .route)
            precondition(standard.style == (style == .automatic ? .globe : style) && standard.focus == nil)
            let deselected = style.placement(for: nil, at: now, framing: .departure)
            precondition(deselected.focus == nil && deselected.style == (style == .automatic ? .terrain : style))
        }
        precondition(FlightFraming.arrival.title(for: nearby, at: now) == "Original destination · SFO")
        nearby.reportedPhase = .diverted
        precondition(FlightFraming.arrival.title(for: nearby, at: now) == "Original destination · SFO")
        precondition(FlightFraming.arrival.title(for: flight, at: now) == "Destination · SFO")
        precondition(FlightFraming.departure.title(for: flight, at: now) == "Departure · HND")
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
        let phone = CGSize(width: 393, height: 306)
        let atlantic = FlightArc(WorldPoint(40.64, -73.78), WorldPoint(51.47, -0.45))
        let east = checkFraming(atlantic, size: CGSize(width: 393, height: 379))
        let west = checkFraming(arc, size: phone)
        precondition((0...40).contains(east) && (0...40).contains(west))
        let airports = Airport.list
        precondition(airports.count >= 400)
        for i in 0..<200 {
            let a = airports[(i * 37) % airports.count], b = airports[(200 + i * 107) % airports.count]
            let path = FlightArc(WorldPoint(a), WorldPoint(b))
            for viewport in [CGSize(width: 320, height: 240), phone, CGSize(width: 393, height: 379)] {
                _ = checkFraming(path, size: viewport)
            }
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
        let march = Date(timeIntervalSince1970: 1_774_008_000)
        let noon = FlightSunlight(at: march)
        let midnight = FlightSunlight(at: march + 43_200)
        precondition(abs(noon.subsolar.lat) < 0.5 && abs(noon.subsolar.lon) < 3)
        precondition(!noon.isDark(at: WorldPoint(51.48, 0).vector))
        precondition(midnight.isDark(at: WorldPoint(51.48, 0).vector))
        precondition(noon.isDark(at: WorldPoint(35.69, 139.69).vector))
        precondition(FlightSunlight(at: Date(timeIntervalSince1970: 1_782_043_200)).subsolar.lat > 23.4)
        precondition(FlightSunlight(at: Date(timeIntervalSince1970: 1_797_854_400)).subsolar.lat < -23.4)
        func darkArea(_ center: WorldPoint) -> Double {
            let polygon = noon.night(in: GlobeProjection(center: center))
            precondition(polygon.first == polygon.last)
            precondition(polygon.allSatisfy { $0.x.isFinite && $0.y.isFinite && hypot($0.x, $0.y) <= 1.0001 })
            var area = 0.0
            for (a, b) in zip(polygon, polygon.dropFirst()) { area += a.x * b.y - a.y * b.x }
            return abs(area) / 2
        }
        precondition(darkArea(noon.subsolar) < 0.001)
        precondition(darkArea(WorldPoint(vector: -noon.direction)) > 3.13)
        precondition(abs(darkArea(WorldPoint(0, noon.subsolar.lon + 90)) - .pi / 2) < 0.002)
        print("Atlas checks passed for route framing, temporary airport views, 200 routes, UTC daylight, rim and date line.")
    }
}
