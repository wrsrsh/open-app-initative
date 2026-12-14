import SwiftUI

/// One coastline data set for the globe and the Passport. No tile requests.
enum WorldOutline {
    static let rings: [[WorldPoint]] = {
        guard let url = Bundle.main.url(forResource: "Coasts", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let polygons = try? JSONDecoder().decode([[[Double]]].self, from: data) else { return [] }
        return polygons.map { ring in ring.compactMap { p in p.count < 2 ? nil : WorldPoint(p[1], p[0]) } }
    }()
    static let vectors: [[SIMD3<Double>]] = rings.map { $0.map(\.vector) }
    static let stations: [SIMD3<Double>] = Airport.list.enumerated().compactMap {
        $0.offset.isMultiple(of: 4) ? WorldPoint($0.element).vector : nil
    }
}

private struct GlobeFrame {
    let size: CGSize
    let center: CGPoint
    let radius: CGFloat
    let camera: GlobeProjection

    init(size: CGSize, trips: [Trip], stations: [Airport] = [], rotation: CGSize, zoom: CGFloat) {
        self.size = size
        let single = trips.count == 1 ? trips.first.map { GlobeRouteFit(arc: $0.arc, size: size) } : nil
        let reference: WorldPoint
        if let single {
            reference = single.reference
        } else if !trips.isEmpty {
            let sum = trips.reduce(SIMD3<Double>.zero) { $0 + $1.arc.point(0.5).vector }
            reference = WorldPoint(vector: sum)
        } else if !stations.isEmpty {
            let sum = stations.reduce(SIMD3<Double>.zero) { $0 + WorldPoint($1).vector }
            reference = WorldPoint(vector: sum)
        } else { reference = WorldPoint(32, -104) }
        let rotated = WorldPoint(reference.lat + rotation.height, reference.lon - rotation.width)
        camera = GlobeProjection(center: rotated)
        let width = max(1, size.width), height = max(1, size.height)
        let scale = single?.radius ?? min(width * 0.47, height * 0.48)
        center = single?.center ?? CGPoint(x: width * 0.5, y: height * 0.56)
        radius = max(1, scale * zoom)
    }

    func point(_ projected: SIMD3<Double>) -> CGPoint {
        CGPoint(x: center.x + projected.x * radius, y: center.y + projected.y * radius)
    }

    func visible(_ location: WorldPoint) -> CGPoint? {
        let v = camera.project(location.vector)
        guard v.z >= 0 else { return nil }
        let p = point(v)
        return CGRect(origin: .zero, size: size).contains(p) ? p : nil
    }

    func path(_ arc: FlightArc, to end: Double = 1) -> Path {
        var line = Path()
        var previous = camera.project(arc.from.vector)
        if previous.z >= 0 { line.move(to: point(previous)) }
        let count = max(16, Int(arc.angle * 30))
        for i in 1...count {
            let current = camera.project(arc.point(end * Double(i) / Double(count)).vector)
            if previous.z >= 0 && current.z < 0 {
                line.addLine(to: point(GlobeProjection.horizon(previous, current)))
            }
            if previous.z < 0 && current.z >= 0 {
                line.move(to: point(GlobeProjection.horizon(previous, current)))
            }
            if current.z >= 0 { line.addLine(to: point(current)) }
            previous = current
        }
        return line
    }

    func heading(_ arc: FlightArc, at fraction: Double) -> Angle {
        let a = point(camera.project(arc.point(fraction - 0.001).vector))
        let b = point(camera.project(arc.point(fraction + 0.001).vector))
        return .radians(atan2(b.y - a.y, b.x - a.x))
    }

    func paintEarth(_ context: inout GraphicsContext, sunlight: FlightSunlight) {
        let r = radius
        let globe = Path(ellipseIn: CGRect(x: center.x - r, y: center.y - r, width: 2 * r, height: 2 * r))
        var stars = Path()
        for i in 1...150 {
            let x = CGFloat((i * 827 + i * i * 347) % 2137) / 2137 * size.width
            let y = CGFloat((i * 589 + i * i * 613) % 3203) / 3203 * size.height
            let diameter: CGFloat = i.isMultiple(of: 8) ? 1.5 : 0.8
            stars.addEllipse(in: CGRect(x: x, y: y, width: diameter, height: diameter))
        }
        context.fill(stars, with: .color(.white.opacity(0.39)))
        context.stroke(globe, with: .color(.cyan.opacity(0.08)), lineWidth: 16)
        context.stroke(globe, with: .color(.cyan.opacity(0.24)), lineWidth: 5)
        let ocean = Gradient(colors: [
            Color(red: 0.047, green: 0.089, blue: 0.18),
            Color(red: 0.04, green: 0.15, blue: 0.27),
            Color(red: 0.09, green: 0.23, blue: 0.38)
        ])
        context.fill(globe, with: .radialGradient(ocean, center: center, startRadius: 0, endRadius: r))
        var land = Path()
        for coastline in WorldOutline.vectors {
            let visible = camera.coastline(coastline)
            guard let start = visible.first else { continue }
            land.move(to: point(start))
            for v in visible.dropFirst() { land.addLine(to: point(v)) }
            land.closeSubpath()
        }
        let north = CGPoint(x: center.x - r * 0.5, y: center.y - r)
        let south = CGPoint(x: center.x + r * 0.6, y: center.y + r)
        let terrain = Gradient(colors: [
            Color(red: 0.30, green: 0.47, blue: 0.53),
            Color(red: 0.13, green: 0.31, blue: 0.32),
            Color(red: 0.06, green: 0.18, blue: 0.19)
        ])
        context.fill(land, with: .linearGradient(terrain, startPoint: north, endPoint: south))
        context.stroke(land, with: .color(.mint.opacity(0.25)), lineWidth: 0.65)
        let sun = camera.project(sunlight.direction)
        let daylight = max(0, min(1, 0.5 + sun.z))
        let glow = Gradient(colors: [
            .cyan.opacity(0.15 * daylight), .blue.opacity(0.04 * daylight), .clear
        ])
        context.fill(globe, with: .radialGradient(glow, center: point(sun), startRadius: 0, endRadius: r * 1.45))
        for step in -5...5 {
            let feather = Double(step) * 0.026
            var shade = Path()
            let night = sunlight.night(in: camera, feather: feather)
            if let first = night.first {
                shade.move(to: point(first))
                for p in night.dropFirst() { shade.addLine(to: point(p)) }
                shade.closeSubpath()
                context.fill(shade, with: .color(Color(red: 0.01, green: 0.01, blue: 0.055).opacity(0.12)))
            }
        }
        var lights = Path(), halos = Path()
        for v in WorldOutline.stations {
            let place = camera.project(v)
            guard place.z > 0, sunlight.isDark(at: v) else { continue }
            let p = point(place)
            guard p.x >= -2, p.x <= size.width + 2, p.y >= -2, p.y <= size.height + 2 else { continue }
            halos.addEllipse(in: CGRect(x: p.x - 1.75, y: p.y - 1.75, width: 3.5, height: 3.5))
            lights.addEllipse(in: CGRect(x: p.x - 0.65, y: p.y - 0.65, width: 1.3, height: 1.3))
        }
        context.fill(halos, with: .color(.orange.opacity(0.15)))
        context.fill(lights, with: .color(Color(red: 1, green: 0.85, blue: 0.56).opacity(0.83)))
        let rim = Gradient(colors: [.clear, .blue.opacity(0.03), .blue.opacity(0.08), .white.opacity(0.28)])
        context.fill(globe, with: .radialGradient(rim, center: center, startRadius: r * 0.86, endRadius: r))
        context.stroke(globe, with: .color(.white.opacity(0.48)), lineWidth: 1.3)
    }
}

struct FlightGlobe: View {
    let trips: [Trip]
    let stations: [Airport]
    let date: Date
    let weather: [String:String]
    let density: FlightDensity?
    let airportTapped: (Airport) -> Void
    let planeTapped: (Trip) -> Void

    @State private var rotation = CGSize.zero
    @State private var zoom: CGFloat = 1
    @GestureState private var drag = CGSize.zero
    @GestureState private var magnification: CGFloat = 1

    private var airports: [Airport] {
        Array(Set(stations + trips.flatMap { [$0.from, $0.to] })).sorted { $0.code < $1.code }
    }

    private func shifted(_ by: CGSize) -> CGSize {
        let factor = 0.32 / zoom
        return CGSize(width: (rotation.width + by.width * factor).truncatingRemainder(dividingBy: 360),
                      height: min(160, max(-160, rotation.height + by.height * factor)))
    }

    private func clamped(_ scale: CGFloat) -> CGFloat { min(8, max(0.4, scale)) }

    private var pan: some Gesture {
        DragGesture(minimumDistance: 5)
            .updating($drag) { value, state, _ in state = value.translation }
            .onEnded { value in rotation = shifted(value.translation) }
    }

    private var pinch: some Gesture {
        MagnifyGesture()
            .updating($magnification) { value, state, _ in state = value.magnification }
            .onEnded { value in zoom = clamped(zoom * value.magnification) }
    }

    var body: some View {
        GeometryReader { geometry in
            let globe = GlobeFrame(size: geometry.size, trips: trips, stations: stations, rotation: shifted(drag),
                                   zoom: clamped(zoom * magnification))
            let sunlight = FlightSunlight(at: date)
            let visibleAirports = airports
            let labels = labelFrames(in: globe, for: visibleAirports)
            ZStack(alignment: .topLeading) {
                Canvas { context, _ in
                    globe.paintEarth(&context, sunlight: sunlight)
                    for t in trips {
                        let line = globe.path(t.arc)
                        let frequency = density?.frequencies[FlightDensity.key(t)] ?? 1
                        let weight = FlightDensity.Weight(frequency)
                        let blue = Color(red: 0.42, green: 0.70, blue: 1)
                        let color = density == nil ? blue : Color(uiColor: weight.color(dark: true))
                        let width = density == nil ? 2.4 : weight.line
                        if density == nil {
                            context.stroke(line, with: .color(blue.opacity(0.22)), lineWidth: 7)
                        }
                        context.stroke(line, with: .color(color), lineWidth: width)
                        if t.phase(at: date) == .aloft {
                            let progress = globe.path(t.arc, to: t.portion(date))
                            context.stroke(progress, with: .color(.cyan), lineWidth: 3.5)
                        }
                    }
                }
                .background(Color(red: 0.019, green: 0.032, blue: 0.061))
                .accessibilityElement()
                .accessibilityLabel("Offline globe")
                .accessibilityValue(stations.isEmpty ? "\(trips.count) routes" : "\(stations.count) saved airports")
                .accessibilityIdentifier("globe.surface")
                .accessibilityAdjustableAction { direction in
                    zoom = clamped(zoom * (direction == .increment ? 1.25 : 0.8))
                }
                .accessibilityAction(named: "Recenter") { rotation = .zero; zoom = 1 }
                .accessibilityAction(named: "Turn east") { rotation.width -= 20 }
                .accessibilityAction(named: "Turn west") { rotation.width += 20 }

                ForEach(visibleAirports) { station in
                    if let p = globe.visible(WorldPoint(station)) {
                        airport(station, at: p, label: labels[station.code])
                    }
                }
                ForEach(trips) { t in
                    if t.phase(at: date) == .aloft {
                        plane(t, in: globe)
                    }
                }
                Text("OFFLINE GLOBE")
                    .font(.system(size: 9, weight: .semibold, design: .rounded)).tracking(1.4)
                    .foregroundStyle(.white.opacity(0.62))
                    .padding(.leading, 18).padding(.top, max(0, geometry.size.height - 23))
                    .allowsHitTesting(false).accessibilityHidden(true)
            }
            .contentShape(Rectangle())
            .simultaneousGesture(pan)
            .simultaneousGesture(pinch)
        }
        .clipped()
    }

    private func labelFrames(in frame: GlobeFrame, for airports: [Airport]) -> [String: CGRect] {
        let pins = airports.compactMap { airport -> FlightMapCaption? in
            guard let point = frame.visible(WorldPoint(airport)) else { return nil }
            let kind: FlightMapCaption.Kind
            if weather[airport.code] != nil { kind = .observation }
            else if !stations.isEmpty { kind = .favorite }
            else if trips.count == 1 { kind = .city }
            else { return nil }
            return FlightMapCaption(code: airport.code, point: point, width: kind == .favorite ? 60 : 144, kind: kind)
        }
        let planes = trips.compactMap { t -> CGPoint? in
            t.phase(at: date) == .aloft ? frame.visible(position(t)) : nil
        }
        return FlightMapCaption.frames(pins, in: frame.size, aircraft: planes)
    }

    @ViewBuilder private func airport(_ a: Airport, at p: CGPoint, label: CGRect?) -> some View {
        let count = density?.visits[a.code]
        let weight = FlightDensity.Weight(count ?? 1)
        let side = count == nil ? 11.0 : weight.dot
        let color = count == nil ? Color.blue : Color(uiColor: weight.color(dark: true))
        let visits = count.map { ", \($0) visits" } ?? ""
        let saved = stations.isEmpty ? "" : ", saved airport"
        let summary = weather[a.code]
        let spoken = a.city + ", " + a.code + saved + visits
        let dot = Circle().fill(color).overlay { Circle().stroke(.white, lineWidth: 1.8) }
            .frame(width: side, height: side)
            .shadow(color: .black.opacity(0.4), radius: 3)
        if let label {
            let center = CGPoint(x: label.midX, y: label.midY)
            if hypot(center.x - p.x, center.y - p.y) > 46 {
                Path { line in
                    line.move(to: p)
                    line.addLine(to: center)
                }.stroke(.white.opacity(0.54), lineWidth: 0.9)
                .allowsHitTesting(false).accessibilityHidden(true)
            }
            dot.onTapGesture { airportTapped(a) }.position(p).accessibilityHidden(true)
            Button { airportTapped(a) } label: {
                HStack(spacing: 4) {
                    if let summary {
                        Text(summary).fontWeight(.bold)
                    } else if !stations.isEmpty {
                        Text("★ " + a.code).fontWeight(.bold)
                    } else {
                        if label.width > 58 { Text(a.city).lineLimit(1) }
                        Text(a.code).fontWeight(.bold).layoutPriority(1)
                    }
                }
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(.white).lineLimit(1).minimumScaleFactor(0.75)
                .padding(.vertical, 5).padding(.horizontal, 8)
                .background(Color(red: 0.04, green: 0.39, blue: 0.88), in: Capsule())
                .shadow(color: .black.opacity(0.30), radius: 4, y: 2)
                .frame(width: label.width, height: label.height).contentShape(Rectangle())
            }
            .buttonStyle(.plain).position(center)
            .accessibilityLabel(spoken).accessibilityValue(summary ?? "")
            .accessibilityHint("Opens airport details")
            .accessibilityIdentifier("globe.airport." + a.code)
        } else {
            Button { airportTapped(a) } label: {
                dot.frame(width: 44, height: 44).contentShape(Rectangle())
            }
            .buttonStyle(.plain).position(p)
            .accessibilityLabel(spoken).accessibilityValue(summary ?? "")
            .accessibilityHint("Opens airport details")
            .accessibilityIdentifier("globe.airport." + a.code)
        }
    }

    private func position(_ t: Trip) -> WorldPoint {
        if t.hasPosition(at: date), let lat = t.latitude, let lon = t.longitude {
            return WorldPoint(lat, lon)
        }
        return t.arc.point(t.portion(date))
    }

    @ViewBuilder private func plane(_ t: Trip, in frame: GlobeFrame) -> some View {
        let fraction = t.portion(date)
        if let p = frame.visible(position(t)) {
            Button { planeTapped(t) } label: {
                Image(systemName: "airplane").font(.system(size: 20, weight: .bold))
                    .rotationEffect(frame.heading(t.arc, at: fraction))
                    .foregroundStyle(.white).frame(width: 32, height: 32)
                    .background(.blue, in: Circle()).overlay { Circle().stroke(.white, lineWidth: 2) }
                    .shadow(color: .black.opacity(0.50), radius: 5, y: 1)
                    .frame(width: 44, height: 44).contentShape(Rectangle())
            }
            .buttonStyle(.plain).position(p)
            .accessibilityLabel("\(t.flight), \(t.hasPosition(at: date) ? "reported position" : "estimated position")")
            .accessibilityIdentifier("globe.flight." + t.flight)
        }
    }
}
