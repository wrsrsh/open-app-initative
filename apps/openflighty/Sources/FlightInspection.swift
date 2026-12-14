import SwiftUI

/// An original, neutral airliner illustration. It makes no claims about
/// aircraft configuration or the livery operating a particular service.
struct AirframeIllustration: View {
    var type: String = ""
    var neutral = false

    private var tones: (Color, Color, Color) {
        if neutral { return (.white, Color(white: 0.9), Color(white: 0.48)) }
        if type.contains("A380") { return (.orange, .red, .indigo) }
        if type.contains("A3") { return (.cyan, .teal, .blue) }
        if type.contains("737") { return (.yellow, .orange, .red) }
        if type.contains("787") { return (.mint, .blue, .purple) }
        return (.cyan, .blue, .indigo)
    }

    var body: some View {
        Canvas { graphics, size in
            let s = min(size.width / 350, size.height / 92)
            graphics.translateBy(x: (size.width - 350 * s) / 2, y: (size.height - 92 * s) / 2)
            graphics.scaleBy(x: s, y: s)
            func shape(_ points: [CGPoint]) -> Path {
                var path = Path()
                path.addLines(points)
                path.closeSubpath()
                return path
            }
            let (light, accent, dark) = tones
            let twoDecks = type.contains("A380")
            if neutral {
                var bank = Path()
                bank.move(to: CGPoint(x: 0, y: 90))
                bank.addLine(to: .init(x: 0, y: 73))
                for n in 0..<10 {
                    let x = CGFloat(n) * 35
                    let y: CGFloat = n.isMultiple(of: 3) ? 66 : 75
                    bank.addQuadCurve(to: .init(x: x + 35, y: y),
                                      control: .init(x: x + 17, y: y - CGFloat((n * 11) % 17) - 4))
                }
                bank.addLine(to: .init(x: 350, y: 90))
                bank.closeSubpath()
                graphics.fill(bank, with: .linearGradient(.init(colors: [.clear, Color.secondary.opacity(0.14)]),
                              startPoint: .init(x: 0, y: 53), endPoint: .init(x: 0, y: 90)))
            }
            let tail = shape([.init(x: 266, y: 43), .init(x: 307, y: 4), .init(x: 320, y: 3), .init(x: 304, y: 47)])
            graphics.fill(tail, with: .linearGradient(Gradient(colors: [accent, dark]),
                                                     startPoint: .init(x: 291, y: 9), endPoint: .init(x: 295, y: 50)))
            if neutral {
                graphics.stroke(tail, with: .color(.gray.opacity(0.6)), lineWidth: 0.55)
                var seam = Path()
                seam.move(to: .init(x: 312, y: 5))
                seam.addLine(to: .init(x: 292, y: 38))
                graphics.stroke(seam, with: .color(.gray.opacity(0.5)), lineWidth: 0.45)
            } else {
                let stripe = shape([.init(x: 275, y: 39), .init(x: 315, y: 17),
                                    .init(x: 312, y: 24), .init(x: 272, y: 44)])
                graphics.fill(stripe, with: .color(light))
                let farWing = shape([.init(x: 129, y: 44), .init(x: 200, y: 20),
                                     .init(x: 208, y: 20), .init(x: 177, y: 46)])
                graphics.fill(farWing, with: .color(.gray))
            }
            var fuselage = Path()
            fuselage.move(to: CGPoint(x: 9, y: 56))
            fuselage.addCurve(to: CGPoint(x: 53, y: 36), control1: .init(x: 16, y: 46), control2: .init(x: 27, y: 36))
            fuselage.addLine(to: CGPoint(x: 264, y: 36))
            fuselage.addCurve(to: CGPoint(x: 339, y: 49), control1: .init(x: 279, y: 36), control2: .init(x: 318, y: 45))
            fuselage.addQuadCurve(to: CGPoint(x: 269, y: 65), control: .init(x: 317, y: 60))
            fuselage.addLine(to: CGPoint(x: 54, y: 65))
            fuselage.addQuadCurve(to: CGPoint(x: 9, y: 56), control: .init(x: 7, y: 65))
            graphics.fill(fuselage, with: .linearGradient(.init(colors: [.white, Color(white: 0.94),
                                                                         Color(white: 0.81), Color(white: 0.6)]),
                                                          startPoint: .init(x: 0, y: 36), endPoint: .init(x: 0, y: 65)))
            graphics.stroke(fuselage, with: .color(.gray.opacity(0.55)), lineWidth: 0.6)
            let cockpit = shape([.init(x: 17, y: 48), .init(x: 24, y: 43), .init(x: 33, y: 43),
                                 .init(x: 34, y: 47), .init(x: 30, y: 48)])
            graphics.fill(cockpit, with: .color(Color(white: 0.18)))
            for i in 0..<40 where i != 17 && i != 18 {
                let frame = CGRect(x: 64 + CGFloat(i) * 5.3, y: 44, width: 2.5, height: 3.6)
                graphics.fill(Path(roundedRect: frame, cornerRadius: 0.9), with: .color(.black.opacity(0.68)))
                if twoDecks {
                    let upper = CGRect(x: frame.origin.x, y: 39, width: 2.5, height: 2.4)
                    graphics.fill(Path(roundedRect: upper, cornerRadius: 0.8), with: .color(.black.opacity(0.65)))
                }
            }
            for x in [51, 155, 161, 278] {
                graphics.stroke(Path(roundedRect: CGRect(x: CGFloat(x), y: 41, width: 5, height: 14), cornerRadius: 1.2),
                                with: .color(.gray), lineWidth: 0.55)
            }
            let stabilizer = shape([.init(x: 296, y: 48), .init(x: 341, y: 44),
                                    .init(x: 306, y: 53), .init(x: 302, y: 51)])
            graphics.fill(stabilizer, with: .color(Color(white: 0.5)))
            if neutral {
                let wing = shape([.init(x: 119, y: 56), .init(x: 205, y: 37), .init(x: 239, y: 34),
                                  .init(x: 177, y: 53), .init(x: 167, y: 61), .init(x: 137, y: 62)])
                graphics.fill(wing, with: .linearGradient(.init(colors: [Color(white: 0.72), Color(white: 0.25)]),
                                  startPoint: .init(x: 168, y: 42), endPoint: .init(x: 168, y: 61)))
                graphics.stroke(wing, with: .color(.black.opacity(0.4)), lineWidth: 0.48)
            } else {
                let wing = shape([.init(x: 120, y: 57), .init(x: 170, y: 54), .init(x: 258, y: 67),
                                  .init(x: 262, y: 58), .init(x: 266, y: 58), .init(x: 262, y: 72), .init(x: 135, y: 64)])
                graphics.fill(wing, with: .linearGradient(.init(colors: [Color(white: 0.5), Color(white: 0.85)]),
                                  startPoint: .init(x: 181, y: 56), endPoint: .init(x: 182, y: 72)))
            }
            func engine(at x: CGFloat, y: CGFloat, scale: CGFloat) {
                let box = CGRect(x: x, y: y, width: 42 * scale, height: 21 * scale)
                let nacelle = Path(roundedRect: box, cornerRadius: 8 * scale)
                graphics.fill(nacelle, with: .linearGradient(.init(colors: [light, accent, dark]),
                    startPoint: .init(x: box.midX, y: box.minY), endPoint: .init(x: box.midX, y: box.maxY)))
                graphics.stroke(nacelle, with: .color(.gray.opacity(0.55)), lineWidth: 0.5)
                let intake = CGRect(x: x - 2 * scale, y: y, width: (neutral ? 6 : 11) * scale, height: box.height)
                let fan = Path(ellipseIn: intake)
                graphics.fill(fan, with: .color(Color(white: 0.16)))
                graphics.stroke(fan, with: .color(.gray), lineWidth: 1.3)
                let hub = CGRect(x: intake.midX - scale, y: intake.midY - scale, width: 2 * scale, height: 2 * scale)
                graphics.fill(Path(ellipseIn: hub), with: .color(.white.opacity(0.72)))
            }
            if twoDecks { engine(at: 173, y: 61, scale: 0.83) }
            let compact = type.contains("737") || type.contains("A32") || type.contains("A220")
            engine(at: 109, y: 55, scale: compact ? 0.8 : 1)
        }.aspectRatio(350 / 92, contentMode: .fit).accessibilityHidden(true)
    }
}

struct FlightTimetable: View {
    @EnvironmentObject private var library: FlightLibrary
    @Environment(\.dynamicTypeSize) private var typeSize
    let trip: Trip
    private var canceled: Bool { trip.reportedPhase == .cancelled }

    var body: some View {
        let day = FlightDay(trip, at: library.now)
        VStack(alignment: .leading, spacing: 17) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Detailed Timetable").font(.title3.bold())
                Text("Gate times are local to each airport.").font(.subheadline).foregroundStyle(.secondary)
            }
            row("Depart", title: "Gate Departure", stop: day.departure)
            Divider()
            row("Arrive", title: "Gate Arrival", stop: day.arrival)
            Divider()
            durationRow(day)
            if let last = trip.refreshed {
                Text("Status received " + last.formatted(date: .abbreviated, time: .shortened))
                    .font(.footnote).foregroundStyle(.secondary)
            }
            if !trip.baggage.isEmpty && !canceled {
                LabeledContent("Baggage claim", value: trip.baggage).font(.subheadline)
            }
        }
        .padding(16)
        .background(Color.surface, in: RoundedRectangle(cornerRadius: 15))
        .overlay { RoundedRectangle(cornerRadius: 15).stroke(Color.secondary.opacity(0.2), lineWidth: 0.75) }
    }

    private func durationRow(_ day: FlightDay) -> some View {
        let planned = duration(trip.scheduledMinutes)
        let saved = canceled ? "Canceled" : duration(day.total)
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 5))
            : AnyLayout(HStackLayout(alignment: .bottom, spacing: 8))
        return layout {
            Text("Total time").font(.subheadline)
            if !typeSize.isAccessibilitySize { Spacer(minLength: 0) }
            column("Scheduled", time: planned, color: .primary)
            column(canceled ? "Status" : day.total == trip.scheduledMinutes ? "Saved" : "Updated",
                   time: saved, color: canceled ? .red : .primary)
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("timeline.total")
    }

    private func row(_ mark: String, title: String, stop: FlightDay.Stop) -> some View {
        let location = stop.airport
        let day = location.time(stop.scheduled, pattern: "EEE, MMM d")
        let change = stop.change != 0
        let nextDay = !location.calendar.isDate(stop.current, inSameDayAs: stop.scheduled)
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 7))
            : AnyLayout(HStackLayout(alignment: .bottom, spacing: 8))
        return VStack(alignment: .leading, spacing: 12) {
            Text((mark + "  ·  " + location.code + "  ·  " + day).uppercased())
                .font(.caption).foregroundStyle(.secondary)
            layout {
                Text(title).font(.subheadline)
                if !typeSize.isAccessibilitySize { Spacer(minLength: 0) }
                column("Scheduled", time: stop.clock(hour24: library.preferences.hour24, original: true),
                       color: .primary)
                column(canceled ? "Status" : change ? "Updated" : "Saved",
                       time: canceled ? "Canceled" : stop.clock(hour24: library.preferences.hour24),
                       color: canceled || stop.change > 0 ? .red : stop.change < 0 ? Color.flightGreen : .primary)
            }
            if !canceled && (change || !stop.place.isEmpty) {
                let date = nextDay ? location.time(stop.current, pattern: "EEE, MMM d") : ""
                let parts = [stop.place, change ? stop.changeText : "", date].filter { !$0.isEmpty }
                Text(parts.joined(separator: "   ·   ")).font(.footnote).foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("timeline." + location.code)
    }

    private func column(_ title: String, time: String, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.caption).foregroundStyle(.secondary)
            Text(time).font(.subheadline.weight(.medium)).monospacedDigit().foregroundStyle(color)
        }
        .lineLimit(1).minimumScaleFactor(0.72).frame(minWidth: 66, alignment: .leading)
    }
}
