import SwiftUI

struct FlightTimetable: View {
    @EnvironmentObject private var library: FlightLibrary
    @Environment(\.dynamicTypeSize) private var typeSize
    let trip: Trip
    private var interruption: String? {
        switch trip.reportedPhase {
        case .cancelled: "Canceled"
        case .diverted: "Diverted"
        default: nil
        }
    }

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
            if !trip.baggage.isEmpty && !day.originalOnly {
                LabeledContent("Baggage claim", value: trip.baggage).font(.subheadline)
                    .accessibilityIdentifier("timeline.baggage")
            }
        }
        .padding(16)
        .background(Color.surface, in: RoundedRectangle(cornerRadius: 15))
        .overlay { RoundedRectangle(cornerRadius: 15).stroke(Color.secondary.opacity(0.2), lineWidth: 0.75) }
    }

    private func durationRow(_ day: FlightDay) -> some View {
        let planned = duration(trip.scheduledMinutes)
        let saved = interruption ?? duration(day.total)
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 5))
            : AnyLayout(HStackLayout(alignment: .bottom, spacing: 8))
        return layout {
            Text("Total time").font(.subheadline)
            if !typeSize.isAccessibilitySize { Spacer(minLength: 0) }
            column("Scheduled", time: planned, color: .primary)
            column(interruption != nil ? "Status" : day.total == trip.scheduledMinutes ? "Saved" : "Updated",
                   time: saved, color: interruption != nil ? .red : .primary)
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
                column(interruption != nil ? "Status" : change ? "Updated" : "Saved",
                       time: interruption ?? stop.clock(hour24: library.preferences.hour24),
                       color: interruption != nil || stop.change > 0 ? .red : stop.change < 0 ? Color.flightGreen : .primary)
            }
            if interruption == nil && (change || !stop.place.isEmpty) {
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
