import SwiftUI

/// Compare one instant, with local dates kept visible across the date line.
/// No phone location is needed and no timezone is inferred from coordinates.
struct FlightClockComparison: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.timeZone) private var zone
    @Environment(\.dynamicTypeSize) private var textSize
    @EnvironmentObject private var library: FlightLibrary
    @State private var event: FlightDay.Event
    @State private var original = false
    let trip: Trip

    init(trip: Trip, event: FlightDay.Event) {
        self.trip = trip
        _event = State(initialValue: event)
    }

    private var day: FlightDay { FlightDay(trip, at: library.now) }
    private var eventStop: FlightDay.Stop { day.stop(for: event) }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    HStack(spacing: 9) {
                        AirlineMark(flight: trip.flight)
                        Text(trip.flight + " · " + trip.compact).font(.headline)
                        Spacer()
                        if trip.source == .example {
                            Text("Sample").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                        }
                    }
                    Picker("Gate event", selection: $event) {
                        ForEach(FlightDay.Event.allCases) { e in
                            Text(e.rawValue).tag(e)
                        }
                    }
                    .pickerStyle(.segmented)
                    .accessibilityIdentifier("clock.events")
                    eventHeader
                    let rows = day.readings(for: event, hour24: library.preferences.hour24,
                                            original: original, deviceZone: zone)
                    VStack(spacing: 0) {
                        ForEach(rows) { reading in
                            if reading.id != rows.first?.id { Divider().padding(.horizontal, 16) }
                            clock(reading)
                        }
                    }
                    .background(Color(uiColor: .secondarySystemGroupedBackground), in: .rect(cornerRadius: 20))
                    Text("All clocks show the same moment. Dates are compared with the local date at \(eventStop.airport.code). The device uses \(zone.identifier.replacingOccurrences(of: "_", with: " ")).")
                        .font(.footnote).foregroundStyle(.secondary)
                }.padding(18)
            }
            .background(Color(uiColor: .systemGroupedBackground).ignoresSafeArea())
            .navigationTitle("Compare times").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }.accessibilityIdentifier("clock.close")
                }
            }
            .onChange(of: event) { _, _ in original = false }
        }
    }

    @ViewBuilder private var eventHeader: some View {
        let phase = trip.phase(at: library.now)
        if day.originalOnly {
            Label(phase == .cancelled ? "Cancelled · Original schedule" : "Diverted · Original route and schedule",
                  systemImage: "exclamationmark.circle.fill")
                .font(.subheadline.weight(.medium)).foregroundStyle(.red)
                .accessibilityIdentifier("clock.interrupted")
        } else if eventStop.change != 0 {
            Toggle(isOn: $original) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Show original schedule").font(.subheadline.weight(.semibold))
                    Text(eventStop.changeText).foregroundStyle(.secondary).font(.caption)
                }
            }.accessibilityIdentifier("clock.original")
        } else {
            Text(event.rawValue + " at " + eventStop.airport.code)
                .font(.subheadline.weight(.medium)).foregroundStyle(.secondary)
        }
    }

    private func clock(_ row: FlightDay.Reading) -> some View {
        let atGate = row.id == (event == .departure ? "departure" : "arrival")
        let layout = textSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6))
                                                  : AnyLayout(HStackLayout(alignment: .center, spacing: 8))
        return layout {
            VStack(alignment: .leading, spacing: 4) {
                Text(row.location).font(.subheadline.weight(.semibold))
                    .foregroundStyle(atGate ? Color.flightBlue : Color.primary)
                Text(row.date + (row.id == "utc" ? "" : " · " + row.offset))
                    .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            if !textSize.isAccessibilitySize { Spacer(minLength: 1) }
            VStack(alignment: textSize.isAccessibilitySize ? .leading : .trailing, spacing: 3) {
                Text(row.clock).font(.title2.weight(.medium)).monospacedDigit()
                    .lineLimit(1).minimumScaleFactor(0.8)
                if row.dayDifference != 0 {
                    Text(row.relativeDay).font(.caption.weight(.semibold)).foregroundStyle(Color.flightBlue)
                }
            }.layoutPriority(1)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel([row.location, row.clock, row.date, row.relativeDay, row.offset].joined(separator: ", "))
        .accessibilityIdentifier("clock." + row.id)
    }
}
