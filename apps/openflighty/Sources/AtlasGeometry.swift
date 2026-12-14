import Foundation

/// Per-flight framing is transient. A user can inspect a terminal and then
/// return to their saved globe or map without changing any preferences.
enum FlightFraming: String, CaseIterable, Sendable {
    case automatic, route, departure, arrival

    func title(for trip: Trip, at date: Date) -> String {
        switch self {
        case .automatic: "Automatic"
        case .route: "Entire route"
        case .departure: "Departure · " + trip.origin
        case .arrival:
            switch trip.phase(at: date) {
            case .diverted, .cancelled: "Original destination · " + trip.destination
            default: "Destination · " + trip.destination
            }
        }
    }
}

enum AtlasStyle: String, CaseIterable, Codable, Sendable {
    case automatic = "Automatic", terrain = "Terrain", satellite = "Satellite", street = "Standard", globe = "Globe"

    var hasDarkWater: Bool { self == .satellite || self == .globe }

    func placement(for trip: Trip?, at date: Date,
                   framing: FlightFraming = .automatic) -> (style: AtlasStyle, focus: Airport?) {
        guard let trip else { return (self == .automatic ? .terrain : self, nil) }
        if framing == .departure || framing == .arrival {
            // The globe has no terminal-level detail. Use the airport map
            // temporarily while preserving any explicit two-dimensional style.
            let local: AtlasStyle = self == .automatic || self == .globe ? .satellite : self
            return (local, framing == .departure ? trip.from : trip.to)
        }
        guard self == .automatic else { return (self, nil) }
        switch trip.phase(at: date) {
        case .cancelled, .diverted:
            return (.terrain, nil)
        case .boarding, .scheduled, .late:
            if framing == .automatic && trip.takeoff.timeIntervalSince(date) <= 90 * 60 {
                return (.satellite, trip.from)
            }
        case .aloft, .landed: break
        }
        // At the scale of a globe the two airport labels collide for short hops.
        return trip.miles >= 1_200 ? (.globe, nil) : (.satellite, nil)
    }
}

/// A geometric approximation for the offline atlas. The subsolar point is
/// computed in UTC, independent of the device and either airport's time zone.
/// Equations adapted from https://aa.usno.navy.mil/faq/sun_approx
struct FlightSunlight: Sendable {
    let subsolar: WorldPoint
    let direction: SIMD3<Double>

    init(at date: Date) {
        let radians = Double.pi / 180
        let day = (date.timeIntervalSince1970 - 946_728_000) / 86_400
        let anomaly = (357.529 + day * 0.98560028) * radians
        let mean = 280.459 + day * 0.98564736
        let ecliptic = (mean + 1.915 * sin(anomaly) + 0.020 * sin(2 * anomaly)) * radians
        let tilt = (23.439 - day * 0.00000036) * radians
        let rightAscension = atan2(cos(tilt) * sin(ecliptic), cos(ecliptic)) / radians
        let latitude = asin(sin(tilt) * sin(ecliptic)) / radians
        subsolar = WorldPoint(latitude, rightAscension - mean - day * 360)
        direction = subsolar.vector
    }

    func isDark(at location: SIMD3<Double>) -> Bool {
        (location * direction).sum() < 0
    }

    /// In an orthographic projection the day/night boundary is half an ellipse.
    /// Close its visible half along the far, unlit edge of the planet.
    func night(in camera: GlobeProjection, feather: Double = 0) -> [SIMD3<Double>] {
        let light = camera.project(direction)
        let length = hypot(light.x, light.y)
        let x = length < 1e-9 ? 1.0 : light.x / length
        let y = length < 1e-9 ? 0.0 : light.y / length
        let depth = min(1, max(-1, light.z + feather * length))
        var boundary: [SIMD3<Double>] = []
        let steps = 80
        boundary.reserveCapacity(2 * steps + 1)
        for i in 0..<(2 * steps) {
            let a = Double.pi * (Double(i) / Double(steps) - 0.5)
            let along = i < steps ? -depth * cos(a) : cos(a)
            let across = sin(a)
            boundary.append(SIMD3(x * along - y * across, y * along + x * across, 0))
        }
        boundary.append(boundary[0])
        return boundary
    }
}

struct WorldPoint: Hashable, Sendable {
    var lat, lon: Double

    init(_ lat: Double, _ lon: Double) {
        self.lat = min(90, max(-90, lat))
        let angle = lon.truncatingRemainder(dividingBy: 360)
        self.lon = angle > 180 ? angle - 360 : angle < -180 ? angle + 360 : angle
    }

    init(_ airport: Airport) {
        self.init(airport.lat, airport.lon)
    }

    init(vector: SIMD3<Double>) {
        self.init(atan2(vector.z, hypot(vector.x, vector.y)) * 180 / .pi,
                  atan2(vector.y, vector.x) * 180 / .pi)
    }

    var vector: SIMD3<Double> {
        let phi = lat * .pi / 180, lambda = lon * .pi / 180
        return .init(cos(phi) * cos(lambda), cos(phi) * sin(lambda), sin(phi))
    }
}

/// A great circle, shared by MapKit, the offline globe and the flat Passport.
struct FlightArc: Sendable {
    let from, to: WorldPoint
    private let origin, tangent: SIMD3<Double>
    let angle: Double

    init(_ from: WorldPoint, _ to: WorldPoint) {
        self.from = from
        self.to = to
        let a = from.vector, b = to.vector
        origin = a
        let dot = min(1, max(-1, (a * b).sum()))
        angle = acos(dot)
        var normal = b - a * dot
        if (normal * normal).sum() < 1e-22 {
            // Coincident and antipodal endpoints have no unique heading.
            let reference = abs(a.x) < 0.9 ? SIMD3(1.0, 0, 0) : SIMD3(0.0, 1, 0)
            normal = reference - a * (reference * a).sum()
        }
        tangent = normal / sqrt((normal * normal).sum())
    }

    func point(_ fraction: Double) -> WorldPoint {
        if fraction <= 0 || angle == 0 { return from }
        if fraction >= 1 { return to }
        let turn = fraction * angle
        return WorldPoint(vector: origin * cos(turn) + tangent * sin(turn))
    }

    func heading(_ fraction: Double) -> Double {
        let left = point(fraction - 0.001), right = point(fraction + 0.001)
        let a = left.lat * .pi / 180, b = right.lat * .pi / 180
        let d = (right.lon - left.lon) * .pi / 180
        return atan2(sin(d) * cos(b), cos(a) * sin(b) - sin(a) * cos(b) * cos(d))
    }

    /// Split the line at ±180° and keep both edge points so a trans-Pacific
    /// route reaches each edge of the Passport without drawing across Asia.
    func flatSegments(steps: Int = 60) -> [[WorldPoint]] {
        var previous = from, segment = [from], result = [[WorldPoint]]()
        let count = max(1, steps)
        for i in 1...count {
            let next = point(Double(i) / Double(count))
            let delta = next.lon - previous.lon
            if abs(delta) > 180 {
                let edge = delta < 0 ? 180.0 : -180.0
                let distance = delta + 2 * edge
                let fraction = distance == 0 ? 0 : (edge - previous.lon) / distance
                let lat = previous.lat + (next.lat - previous.lat) * fraction
                segment.append(WorldPoint(lat, edge))
                result.append(segment)
                segment = [WorldPoint(lat, -edge)]
            }
            segment.append(next)
            previous = next
        }
        result.append(segment)
        return result
    }
}

extension Trip {
    var arc: FlightArc { FlightArc(WorldPoint(from), WorldPoint(to)) }
}

/// Frame a selected arc in the area that remains above the flight card.
/// The camera stays north-up. Leave a 44-point hit target around either pin
/// and room on the trailing side for the vertical map controls.
struct GlobeRouteFit: Sendable {
    let reference: WorldPoint
    let center: CGPoint
    let radius: CGFloat

    init(arc: FlightArc, size: CGSize) {
        let width = max(1, size.width), height = max(1, size.height)
        let middle = arc.point(0.5)
        // Bias the camera toward the equator to show the curved horizon.
        // Pull back for very long arcs so neither endpoint goes behind Earth.
        let tilt = min(26, max(0, 78 - 90 * arc.angle / .pi))
        let samples = (0...24).map { arc.point(Double($0) / 24).vector }
        func fit(_ degrees: Double) -> (WorldPoint, CGPoint, CGFloat) {
            let target = WorldPoint(middle.lat - (middle.lat < 0 ? -degrees : degrees), middle.lon)
            let camera = GlobeProjection(center: target)
            let points = samples.map(camera.project)
            let x = max(0.25, points.map { abs($0.x) }.max() ?? 1)
            let lo = points.map(\.y).min() ?? 0
            let hi = points.map(\.y).max() ?? 0
            let fitX = max(30, width * 0.5 - 62) / x
            let fitY = max(40, height - 145) / max(0.20, hi - lo)
            let scale = min(width * 0.78, height * 0.90, fitX, fitY)
            let origin = CGPoint(x: width * 0.5 - 26, y: height * 0.51 - (lo + hi) * scale / 2)
            return (target, origin, scale)
        }
        let first = fit(tilt)
        let sky = middle.lat < 0 ? height - first.1.y - first.2 : first.1.y - first.2
        let excess = max(0, sky - height * 0.10)
        if excess > 1, tilt > 0 {
            let degrees = max(0, tilt - excess / max(1, first.2) * 180 / .pi)
            (reference, center, radius) = fit(degrees)
        } else {
            (reference, center, radius) = first
        }
    }

    /// A route caption is 144 points wide. On short hops place the pair on
    /// opposite sides of the arc while leaving both pin locations unchanged.
    static func caption(for pin: CGPoint, other: CGPoint?, in size: CGSize) -> CGPoint {
        var above = pin.y >= size.height - 65
        if let other, abs(pin.y - other.y) < 62, abs(pin.x - other.x) < 220 {
            above = pin.y == other.y ? pin.x < other.x : pin.y < other.y
        }
        let y = min(size.height - 28, max(32, pin.y + (above ? -27 : 27)))
        let toolsTop = min(61, size.height - 150)
        let byTools = size.height >= 176 && y > toolsTop - 18 && y < toolsTop + 132 + 18
        let limit = size.width - (byTools ? 138 : 75)
        let x = pin.x + (pin.x < size.width * 0.5 - 26 ? 30 : -30)
        return CGPoint(x: min(limit, max(75, x)), y: y)
    }
}

/// Place a map caption independently of the projected airport. A leader
/// connects displaced text to the original pin. An empty result means only
/// the pin fits. Neither airports nor aircraft move to make room for labels.
struct FlightMapCaption: Sendable {
    enum Kind: Int, Sendable { case observation, city, favorite }
    let code: String
    let point: CGPoint
    let width: CGFloat
    let kind: Kind

    static func controls(in size: CGSize) -> CGRect {
        guard size.height >= 176 else { return .null }
        let top = min(61, size.height - 150)
        return CGRect(x: size.width - 66, y: top - 5, width: 66, height: 152)
    }

    static func safeArea(in size: CGSize) -> CGRect {
        let top: CGFloat = size.height >= 225 ? 48 : min(size.height * 0.14, 25)
        let bottom = min(32, size.height * 0.14)
        return CGRect(x: 6, y: top, width: max(0, size.width - 12), height: max(0, size.height - top - bottom))
    }

    static func frames(_ requests: [Self], in size: CGSize, aircraft: [CGPoint] = []) -> [String: CGRect] {
        let safe = safeArea(in: size)
        guard safe.height >= 44, safe.width >= 46 else { return [:] }
        let controls = controls(in: size)
        let planes = aircraft.map { CGRect(x: $0.x - 22, y: $0.y - 22, width: 44, height: 44) }
        let visible = CGRect(origin: .zero, size: size).insetBy(dx: -32, dy: -32)
        let pins = requests.filter { visible.contains($0.point) }.sorted {
            $0.kind == $1.kind ? $0.code < $1.code : $0.kind.rawValue < $1.kind.rawValue
        }
        func choices(for pin: Self, compact: Bool = false) -> [CGRect] {
            if compact && (pin.kind != .city || pin.width <= 58) { return [] }
            let source = compact ? Self(code: pin.code, point: pin.point, width: 58, kind: .city) : pin
            return source.candidates(in: size, safe: safe, controls: controls, pins: pins).filter { frame in
                if planes.contains(where: { frame.intersects($0) }) { return false }
                let padded = frame.insetBy(dx: -5, dy: -5)
                return !pins.contains(where: { padded.contains($0.point) })
            }
        }
        // Consider both endpoints together. A greedy placement can leave no
        // room for the other city even when there is a clear pair of slots.
        if pins.count == 2, pins[0].code != pins[1].code {
            func pair(_ a: [CGRect], _ b: [CGRect]) -> [String: CGRect]? {
                for first in a {
                    if let second = b.first(where: { !$0.intersects(first) }) {
                        return [pins[0].code: first, pins[1].code: second]
                    }
                }
                return nil
            }
            let a = choices(for: pins[0]), b = choices(for: pins[1])
            if let result = pair(a, b) { return result }
            let shortA = choices(for: pins[0], compact: true), shortB = choices(for: pins[1], compact: true)
            if let result = pair(a, shortB) ?? pair(shortA, b) ?? pair(shortA, shortB) { return result }
        }
        var result = [String: CGRect]()
        for pin in pins {
            let positions = choices(for: pin)
            result[pin.code] = positions.first { frame in
                !result.values.contains(where: { frame.intersects($0) })
            }
        }
        return result
    }

    private func candidates(in size: CGSize, safe: CGRect, controls: CGRect, pins: [Self]) -> [CGRect] {
        let w = min(safe.width, max(44, width))
        let peer = pins.count == 2 ? pins.first { $0.code != code }?.point : nil
        let suggested = GlobeRouteFit.caption(for: point, other: peer, in: size)
        let x = kind == .city && width > 58 ? suggested.x : point.x
        let y = point.y + (suggested.y < point.y ? -32 : 32)
        let reach: CGFloat = kind == .favorite ? 113 : 180
        var options = [(frame: CGRect, cost: CGFloat)]()
        for distance: CGFloat in [32, 46, 67, 92, 118, 14] {
            for dy in [distance, -distance] {
                let cy = max(safe.minY + 22, min(safe.maxY - 22, point.y + dy))
                let nearTools = cy - 22 <= controls.maxY && cy + 22 >= controls.minY
                let right = nearTools ? min(safe.maxX, controls.minX - 2) : safe.maxX
                let left = safe.minX + w / 2, last = right - w / 2
                guard left <= last else { continue }
                let target = max(left, min(last, x))
                for cx in [target, max(left, target - 46), min(last, target + 46), left, last] {
                    let d = hypot(cx - point.x, cy - point.y)
                    guard d <= reach else { continue }
                    let frame = CGRect(x: cx - w / 2, y: cy - 22, width: w, height: 44)
                    let cost = d + 0.72 * abs(cx - x) + 0.28 * abs(cy - y)
                    options.append((frame, cost))
                }
            }
        }
        return options.sorted { $0.cost < $1.cost }.map(\.frame)
    }
}

/// Orthographic view coordinates in units of Earth radius. Positive z faces
/// the viewer and positive y points down, matching the SwiftUI canvas.
struct GlobeProjection: Sendable {
    private let right, down, facing: SIMD3<Double>

    init(center: WorldPoint) {
        let phi = center.lat * .pi / 180, lambda = center.lon * .pi / 180
        right = SIMD3(-sin(lambda), cos(lambda), 0)
        down = SIMD3(sin(phi) * cos(lambda), sin(phi) * sin(lambda), -cos(phi))
        facing = center.vector
    }

    func project(_ v: SIMD3<Double>) -> SIMD3<Double> {
        SIMD3((v * right).sum(), (v * down).sum(), (v * facing).sum())
    }

    /// The intersection lies in the plane z=0. Normalize the chord to
    /// prevent coastlines and partially hidden flight arcs falling short.
    static func horizon(_ a: SIMD3<Double>, _ b: SIMD3<Double>) -> SIMD3<Double> {
        let p = a + (b - a) * (a.z / (a.z - b.z))
        let norm = hypot(p.x, p.y)
        return norm < 1e-10 ? SIMD3(1, 0, 0) : SIMD3(p.x / norm, p.y / norm, 0)
    }

    /// Clip each coastal ring to the hemisphere. Close hidden stretches
    /// along the visible rim instead of cutting a chord across the ocean.
    func coastline(_ ring: [SIMD3<Double>]) -> [SIMD3<Double>] {
        let projected = ring.map(project)
        guard let start = projected.firstIndex(where: { $0.z >= 0 }) else { return [] }
        var previous = projected[start]
        var output = [previous]
        for index in 1...projected.count {
            let next = projected[(index + start) % projected.count]
            if previous.z >= 0 && next.z < 0 {
                output.append(Self.horizon(previous, next))
            }
            if previous.z < 0 && next.z >= 0, let exit = output.last {
                let entry = Self.horizon(previous, next)
                let first = atan2(exit.y, exit.x)
                let difference = atan2(entry.y, entry.x) - first
                let sweep = atan2(sin(difference), cos(difference))
                let steps = max(1, Int(ceil(abs(sweep) / 0.04)))
                for step in 1...steps {
                    let angle = first + sweep * Double(step) / Double(steps)
                    output.append(SIMD3(cos(angle), sin(angle), 0))
                }
            }
            if next.z >= 0 { output.append(next) }
            previous = next
        }
        return output
    }
}
