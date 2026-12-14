import SwiftUI

/// An original, neutral airliner illustration. It makes no claims about
/// aircraft configuration or the livery operating a particular service.
struct AirframeIllustration: View {
    var type: String = ""

    private var tones: (Color, Color, Color) {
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
            let tail = shape([.init(x: 267, y: 49), .init(x: 305, y: 6), .init(x: 317, y: 5), .init(x: 312, y: 46)])
            graphics.fill(tail, with: .linearGradient(Gradient(colors: [accent, dark]),
                                                     startPoint: .init(x: 291, y: 9), endPoint: .init(x: 295, y: 50)))
            let stripe = shape([.init(x: 275, y: 41), .init(x: 315, y: 18), .init(x: 314, y: 25), .init(x: 272, y: 46)])
            graphics.fill(stripe, with: .color(light))
            let farWing = shape([.init(x: 129, y: 44), .init(x: 200, y: 20), .init(x: 208, y: 20), .init(x: 177, y: 46)])
            graphics.fill(farWing, with: .color(.gray))
            var fuselage = Path()
            fuselage.move(to: CGPoint(x: 9, y: 52))
            fuselage.addCurve(to: CGPoint(x: 53, y: 36), control1: .init(x: 19, y: 44), control2: .init(x: 29, y: 36))
            fuselage.addLine(to: CGPoint(x: 264, y: 36))
            fuselage.addCurve(to: CGPoint(x: 339, y: 49), control1: .init(x: 279, y: 36), control2: .init(x: 318, y: 45))
            fuselage.addQuadCurve(to: CGPoint(x: 269, y: 65), control: .init(x: 317, y: 60))
            fuselage.addLine(to: CGPoint(x: 54, y: 65))
            fuselage.addQuadCurve(to: CGPoint(x: 9, y: 52), control: .init(x: 13, y: 65))
            graphics.fill(fuselage, with: .linearGradient(.init(colors: [.white, Color(white: 0.94),
                                                                         Color(white: 0.81), Color(white: 0.6)]),
                                                          startPoint: .init(x: 0, y: 36), endPoint: .init(x: 0, y: 65)))
            graphics.stroke(fuselage, with: .color(.gray.opacity(0.55)), lineWidth: 0.6)
            let cockpit = shape([.init(x: 20, y: 46), .init(x: 28, y: 41), .init(x: 41, y: 41),
                                 .init(x: 42, y: 45), .init(x: 33, y: 47)])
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
            let nearWing = shape([.init(x: 120, y: 57), .init(x: 170, y: 54), .init(x: 258, y: 67),
                                  .init(x: 262, y: 58), .init(x: 266, y: 58), .init(x: 262, y: 72), .init(x: 135, y: 64)])
            graphics.fill(nearWing, with: .linearGradient(.init(colors: [Color(white: 0.5), Color(white: 0.85)]),
                                                         startPoint: .init(x: 181, y: 56), endPoint: .init(x: 182, y: 72)))
            func engine(at x: CGFloat, y: CGFloat, scale: CGFloat) {
                let box = CGRect(x: x, y: y, width: 42 * scale, height: 21 * scale)
                let nacelle = Path(roundedRect: box, cornerRadius: 8 * scale)
                graphics.fill(nacelle, with: .linearGradient(.init(colors: [light, accent, dark]),
                    startPoint: .init(x: box.midX, y: box.minY), endPoint: .init(x: box.midX, y: box.maxY)))
                let intake = CGRect(x: x - 2 * scale, y: y, width: 11 * scale, height: box.height)
                let fan = Path(ellipseIn: intake)
                graphics.fill(fan, with: .color(Color(white: 0.16)))
                graphics.stroke(fan, with: .color(.gray), lineWidth: 1.3)
                let hub = CGRect(x: intake.midX - scale, y: intake.midY - scale, width: 2 * scale, height: 2 * scale)
                graphics.fill(Path(ellipseIn: hub), with: .color(.white.opacity(0.72)))
            }
            if twoDecks { engine(at: 173, y: 61, scale: 0.83) }
            engine(at: 105, y: 57, scale: 1)
        }.aspectRatio(350 / 92, contentMode: .fit).accessibilityHidden(true)
    }
}

struct FlightTimetable: View {
    @EnvironmentObject private var library: FlightLibrary
    let trip: Trip

    var body: some View {
        VStack(alignment: .leading, spacing: 17) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Detailed Timeline").font(.title2.bold())
                Text("Gate times are local to each airport.").font(.footnote).foregroundStyle(.secondary)
            }
            Divider()
            row("Gate Departure", location: trip.from, original: trip.departure, updated: trip.takeoff)
            Divider()
            row("Gate Arrival", location: trip.to, original: trip.arrival, updated: trip.touchdown)
            Divider()
            HStack {
                Text("Total time")
                Spacer()
                Text(duration(trip.scheduledMinutes)).foregroundStyle(.secondary)
                Text(duration(Int(trip.touchdown.timeIntervalSince(trip.takeoff) / 60)))
                    .fontWeight(.semibold).frame(minWidth: 86, alignment: .trailing)
            }.font(.subheadline)
            if let last = trip.refreshed {
                Text("Status received " + last.formatted(date: .abbreviated, time: .shortened))
                    .font(.footnote).foregroundStyle(.secondary)
            }
            if !trip.baggage.isEmpty {
                LabeledContent("Baggage claim", value: trip.baggage)
                    .font(.subheadline)
            }
        }.padding(18).background(Color.surface, in: RoundedRectangle(cornerRadius: 20))
    }

    private func row(_ title: String, location: Airport, original: Date, updated: Date) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(location.code + "  ·  " + location.time(original, pattern: "EEE, MMM d").uppercased())
                .font(.caption.weight(.medium)).foregroundStyle(.secondary)
            HStack(alignment: .bottom, spacing: 9) {
                Text(title).font(.subheadline.weight(.medium))
                Spacer(minLength: 2)
                column("Scheduled", time: library.preferences.clock(original, at: location), color: .primary)
                let canceled = trip.reportedPhase == .cancelled
                column(canceled ? "Status" : updated == original ? "Saved" : "Updated",
                       time: canceled ? "Canceled" : library.preferences.clock(updated, at: location),
                       color: canceled || updated > original ? .red : Color.flightGreen)
            }.lineLimit(1).minimumScaleFactor(0.72)
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("timeline." + location.code)
            if !location.calendar.isDate(original, inSameDayAs: updated) {
                Text("Updated " + location.time(updated, pattern: "EEE, MMM d")).font(.caption).foregroundStyle(.secondary)
            }
        }
    }

    private func column(_ title: String, time: String, color: Color) -> some View {
        VStack(alignment: .trailing, spacing: 3) {
            Text(title).font(.caption).foregroundStyle(.secondary)
            Text(time).font(.system(size: 17, weight: .semibold, design: .rounded)).foregroundStyle(color)
        }.frame(minWidth: 76, alignment: .trailing)
    }
}
