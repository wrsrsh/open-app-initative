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
        let waypoint = point(arc.point(0.37))
        let labels: [FlightMapCaption] = [
            .init(code: "A", point: a, width: 144, kind: .city),
            .init(code: "B", point: b, width: 144, kind: .city)
        ]
        let solved = FlightMapCaption.frames(labels, in: size, aircraft: [waypoint])
        precondition(solved.count == 2, "Both airport names or codes must be visible")
        let clear = CGRect(x: waypoint.x - 22, y: waypoint.y - 22, width: 44, height: 44)
        for tag in solved.values {
            precondition(tag.width == 58 || tag.width == 144)
            precondition(!tag.intersects(clear) && FlightMapCaption.safeArea(in: size).contains(tag))
            precondition(!tag.intersects(FlightMapCaption.controls(in: size)))
        }
        precondition(!solved["A"]!.intersects(solved["B"]!))
        return frame.center.y - frame.radius
    }

    /// A label can stay against the left margin as the globe rotates. The
    /// aircraft position directly measures the gesture.
    static func checkRecordedPan(_ flight: Trip, at now: Date) {
        let location = flight.arc.point(flight.portion(now))
        let viewports = [(320, 568), (375, 667), (375, 812), (390, 844), (393, 852),
                         (402, 874), (430, 932), (440, 956), (768, 1024), (834, 1194)]
        for (w, h) in viewports {
            let size = CGSize(width: CGFloat(w), height: CGFloat(h) * 0.36)
            let fit = GlobeRouteFit(arc: flight.arc, size: size)
            let bounds = CGRect(origin: .zero, size: size)
            let controls = FlightMapCaption.controls(in: size)
            func verify(_ dx: Double) -> CGPoint {
                let center = WorldPoint(fit.reference.lat, fit.reference.lon - dx * 0.32)
                let camera = GlobeProjection(center: center)
                func project(_ location: WorldPoint) -> CGPoint? {
                    let v = camera.project(location.vector)
                    let point = CGPoint(x: fit.center.x + fit.radius * v.x, y: fit.center.y + fit.radius * v.y)
                    return v.z >= 0 && bounds.contains(point) ? point : nil
                }
                guard let marker = project(location) else { preconditionFailure("Missing plane on \(size)") }
                precondition(!controls.contains(marker))
                let plane = CGRect(x: marker.x - 22, y: marker.y - 22, width: 44, height: 44)
                let visible = [flight.from, flight.to].compactMap { airport -> FlightMapCaption? in
                    guard let point = project(WorldPoint(airport)) else { return nil }
                    return FlightMapCaption(code: airport.code, point: point, width: 144, kind: .city)
                }
                let labels = FlightMapCaption.frames(visible, in: size, aircraft: [marker])
                precondition(labels.count == visible.count && labels["HND"] != nil)
                for label in labels.values {
                    precondition(!label.intersects(plane) && !label.intersects(controls))
                }
                return marker
            }
            let start = verify(0)
            let panned = verify(Double(w) * 0.39)
            precondition(panned.x > start.x + 15)
        }
    }

    static func checkMapLabels() {
        let large = CGSize(width: 393, height: 306)
        // The recorded pan places San Francisco beside the map controls,
        // with the aircraft directly under the old caption position.
        let flight = CGPoint(x: 257, y: 138)
        let panned: [FlightMapCaption] = [
            .init(code: "HND", point: CGPoint(x: 172, y: 191), width: 144, kind: .city),
            .init(code: "SFO", point: CGPoint(x: 389, y: 109), width: 144, kind: .city)
        ]
        let plane = CGRect(x: flight.x - 22, y: flight.y - 22, width: 44, height: 44)
        let labels = FlightMapCaption.frames(panned, in: large, aircraft: [flight])
        precondition(labels.count == 2 && !labels["SFO"]!.intersects(plane))
        precondition(labels == FlightMapCaption.frames(panned.reversed(), in: large, aircraft: [flight]))
        precondition(!labels["SFO"]!.intersects(labels["HND"]!))
        let stations: [FlightMapCaption] = [
            .init(code: "SFO", point: CGPoint(x: 122, y: 226), width: 58, kind: .favorite),
            .init(code: "LAX", point: CGPoint(x: 128, y: 239), width: 58, kind: .favorite),
            .init(code: "JFK", point: CGPoint(x: 232, y: 225), width: 58, kind: .favorite),
            .init(code: "LHR", point: CGPoint(x: 304, y: 118), width: 58, kind: .favorite)
        ]
        let saved = FlightMapCaption.frames(stations, in: CGSize(width: 393, height: 361))
        precondition(saved.count == 4 && !saved["SFO"]!.intersects(saved["LAX"]!))
        for viewport in [CGSize(width: 320, height: 240), large, CGSize(width: 393, height: 379),
                         CGSize(width: 430, height: 740), CGSize(width: 820, height: 330)] {
            let controls = FlightMapCaption.controls(in: viewport)
            let area = FlightMapCaption.safeArea(in: viewport)
            for x in [-18.0, 0, 28, viewport.width / 2, viewport.width - 3] as [CGFloat] {
                for y in [2.0, 64, 125, viewport.height - 9] as [CGFloat] {
                    let point = CGPoint(x: x, y: y)
                    let reading = FlightMapCaption(code: "HND", point: point, width: 141, kind: .observation)
                    let result = FlightMapCaption.frames([reading], in: viewport)
                    guard let label = result["HND"] else {
                        preconditionFailure("No weather label for \(point) in \(viewport)")
                    }
                    precondition(area.contains(label) && label.height == 44 && label.width == 141)
                    precondition(!label.intersects(controls) && !label.contains(point))
                }
            }
        }
        precondition(FlightMapCaption.frames(panned, in: .zero).isEmpty)
        let far = FlightMapCaption(code: "SFO", point: CGPoint(x: -600, y: 42), width: 144, kind: .city)
        precondition(FlightMapCaption.frames([far], in: large).isEmpty)
    }

    static func main() {
        checkMapLabels()
        let now = Date(timeIntervalSince1970: 1_797_159_600)
        let flight = Trip(flight: "JL 2", airline: "Japan Airlines", origin: "HND", destination: "SFO",
                          departure: now, arrival: now + 33000, source: .example)
        checkRecordedPan(RouteExample.samples(now)[0], at: now)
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
        print("Atlas checks passed for 200 routes, 10 pan viewports, map labels, aircraft clearance, temporary airport views, UTC daylight, rim and date line.")
    }
}
