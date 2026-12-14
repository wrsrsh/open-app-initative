import SwiftUI

/// This list is a read-only snapshot of the report period, including the
/// exact gate times behind each duration. Booking codes and notes stay
/// out of these views. The aggregate Share action remains on the report.
struct AircraftBreakdown: View {
    @EnvironmentObject private var library: FlightLibrary
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var textSize
    let group: PassportMetrics.Breakdown
    let period: String

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 12) {
                    summary
                    ForEach(group.flights) { trip in
                        NavigationLink(value: trip) { row(trip) }
                            .buttonStyle(.plain)
                            .accessibilityIdentifier("aircraft.list." + trip.flight.filter { !$0.isWhitespace })
                            .accessibilityHint("Open the saved timetable")
                    }
                }.padding(16)
            }
            .background(Color(uiColor: .systemGroupedBackground).ignoresSafeArea())
            .navigationTitle("Flights").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }.accessibilityIdentifier("aircraft.list.close")
                }
            }
            .navigationDestination(for: Trip.self) { trip in timetable(trip) }
        }
    }

    private var summary: some View {
        let totals = group.totals
        let count = totals.flights == 1 ? "1 flight" : "\(totals.flights) flights"
        return VStack(alignment: .leading, spacing: 7) {
            Text(group.field.rawValue + " · " + period)
                .font(.subheadline.weight(.medium)).foregroundStyle(.secondary)
                .accessibilityIdentifier("aircraft.list.period")
            Text(totals.id).font(.largeTitle.bold())
                .accessibilityIdentifier("aircraft.list.name")
            Text(count + " · " + duration(totals.minutes) + " · " + library.preferences.distance(totals.miles))
                .font(.headline).monospacedDigit()
                .accessibilityIdentifier("aircraft.list.totals")
            if group.flights.contains(where: { $0.source == .example }) {
                Text("Includes sample flights").font(.footnote).foregroundStyle(.secondary)
            }
        }.padding(.horizontal, 4).padding(.bottom, 7)
    }

    private func row(_ trip: Trip) -> some View {
        let layout = textSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6))
            : AnyLayout(HStackLayout(alignment: .center, spacing: 8))
        let name = [trip.flight, trip.airline].filter { !$0.isEmpty }.joined(separator: " · ")
        let day = trip.from.time(trip.departure, pattern: "EEE, MMM d, yyyy")
        let length = duration(FlightDay(trip, at: library.now).total)
        let distance = library.preferences.distance(trip.miles)
        return layout {
            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 7) {
                    AirlineMark(flight: trip.flight)
                    Text(name).font(.footnote.weight(.medium))
                }
                Text(trip.compact).font(.title3.bold())
                Text(day).font(.footnote).foregroundStyle(.secondary)
            }
            if !textSize.isAccessibilitySize { Spacer(minLength: 0) }
            VStack(alignment: textSize.isAccessibilitySize ? .leading : .trailing, spacing: 5) {
                Text(length).font(.headline)
                Text(distance).font(.footnote).foregroundStyle(.secondary)
            }.monospacedDigit().layoutPriority(1)
            if !textSize.isAccessibilitySize {
                Image(systemName: "chevron.right").font(.caption.bold()).foregroundStyle(.tertiary)
            }
        }
        .padding(16).frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(uiColor: .secondarySystemGroupedBackground), in: .rect(cornerRadius: 17))
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel([name, trip.compact, day, length, distance].joined(separator: ", "))
    }

    private func timetable(_ trip: Trip) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 5) {
                    Text(trip.route).font(.title2.bold()).accessibilityIdentifier("aircraft.entry.route")
                    Text([trip.airline, trip.aircraft].filter { !$0.isEmpty }.joined(separator: " · "))
                        .font(.subheadline).foregroundStyle(.secondary)
                    if trip.source == .example {
                        Text("Sample itinerary").font(.caption.weight(.medium)).foregroundStyle(.secondary)
                    }
                }
                let fields: [FlightReportStatistics.Rank] = [.registration, .cabin, .seat]
                ForEach(fields) { field in
                    let value = field.value(for: trip)
                    if !value.isEmpty {
                        LabeledContent(field.rawValue, value: value)
                            .accessibilityIdentifier("aircraft.entry." + field.rawValue)
                    }
                }
                FlightTimetable(trip: trip)
            }.padding(16)
        }
        .background(Color(uiColor: .systemGroupedBackground).ignoresSafeArea())
        .navigationTitle(trip.flight).navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Done") { dismiss() }.accessibilityIdentifier("aircraft.entry.close")
            }
        }
    }
}
