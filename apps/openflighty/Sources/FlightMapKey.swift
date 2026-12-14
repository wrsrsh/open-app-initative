import SwiftUI

extension FlightDensity.Weight {
    func color(dark: Bool) -> UIColor {
        switch (self, dark) {
        case (.once, false): UIColor(red: 0.34, green: 0.55, blue: 0.98, alpha: 1)
        case (.repeated, false): UIColor(red: 0.21, green: 0.41, blue: 0.83, alpha: 1)
        case (.frequent, false): UIColor(red: 0.10, green: 0.18, blue: 0.38, alpha: 1)
        case (.once, true): UIColor(red: 0.59, green: 0.70, blue: 0.82, alpha: 1)
        case (.repeated, true): UIColor(red: 0.75, green: 0.84, blue: 0.92, alpha: 1)
        case (.frequent, true): UIColor(red: 0.88, green: 0.93, blue: 0.98, alpha: 1)
        }
    }
}

struct FlightMapKey: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    let density: FlightDensity
    let satellite: Bool

    var body: some View {
        NavigationStack {
            List {
                Section {
                    HStack {
                        Text("Airport visits").frame(maxWidth: .infinity, alignment: .leading)
                        Text("Route flights").frame(maxWidth: .infinity, alignment: .leading)
                    }.font(.subheadline.weight(.semibold))
                    ForEach(FlightDensity.Weight.allCases.reversed(), id: \.rawValue) { weight in
                        let tint = Color(uiColor: weight.color(dark: satellite || colorScheme == .dark))
                        HStack {
                            HStack(spacing: 15) {
                                Circle().fill(tint).frame(width: weight.dot, height: weight.dot).frame(width: 25)
                                Text(weight.label + (weight == .once ? " visit" : " visits"))
                            }.frame(maxWidth: .infinity, alignment: .leading)
                            HStack(spacing: 15) {
                                Capsule().fill(tint).frame(width: 32, height: weight.line)
                                Text(weight.label + (weight == .once ? " flight" : " flights"))
                            }.frame(maxWidth: .infinity, alignment: .leading)
                        }.font(.subheadline).padding(.vertical, 6)
                    }
                } footer: {
                    Text("A connection under eight hours counts as one airport visit. Longer stops and roundtrips count both arrival and departure.")
                }
                Section("Filtered history") {
                    LabeledContent("Airports", value: "\(density.visits.count)")
                    LabeledContent("Routes", value: "\(density.frequencies.count)")
                    if density.omitted > 0 {
                        Text("\(density.omitted) less frequent routes are hidden to keep the map readable. Counts include all matching flights.")
                            .font(.footnote)
                    }
                    ForEach(density.visits.keys.sorted(), id: \.self) { code in
                        LabeledContent(code, value: "\(density.visits[code, default: 0])")
                    }
                }
            }
            .navigationTitle("Map key").navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Done") { dismiss() }.accessibilityIdentifier("map.key.close") }
        }.presentationDetents([.large])
    }
}

struct PastFlightRow: View {
    let trip: Trip
    var body: some View {
        HStack(spacing: 15) {
            AirlineMark(flight: trip.flight).scaleEffect(1.45).frame(width: 29)
            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 6) {
                    Text(trip.origin)
                    Image(systemName: "arrow.right.circle.fill").font(.caption)
                    Text(trip.destination)
                }.font(.system(size: 18, weight: .bold, design: .rounded))
                Text(trip.route).foregroundStyle(.secondary).font(.subheadline)
            }
            Spacer(minLength: 4)
            VStack(alignment: .trailing, spacing: 5) {
                Text(trip.from.time(trip.departure, pattern: "dd MMM yyyy")).font(.subheadline.weight(.semibold))
                HStack(spacing: 5) {
                    if trip.source == .example { Image(systemName: "circle.dotted").accessibilityLabel("Sample") }
                    Text(trip.flight)
                }.foregroundStyle(.secondary).font(.caption)
            }
        }
        .lineLimit(1).minimumScaleFactor(0.75)
        .padding(.vertical, 17).padding(.horizontal, 20)
        .contentShape(Rectangle())
    }
}
