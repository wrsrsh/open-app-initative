import SwiftUI

struct FlightClockCard: View {
    @EnvironmentObject private var library: FlightLibrary
    let trip: Trip
    let openStation: (Airport) -> Void

    private var phase: FlightPhase { trip.phase(at: library.now) }
    private var hour24: Bool { library.preferences.hour24 }
    private var alarm: Bool { phase == .cancelled || phase == .diverted }
    private var tint: Color {
        if alarm || phase == .late || (phase == .landed && trip.arrivalDelay > 0) { return .red }
        return .flightGreen
    }

    var body: some View {
        let day = FlightDay(trip, at: library.now)
        VStack(alignment: .leading, spacing: 11) {
            banner(day)
            stop(day.departure, departing: true)
            HStack(spacing: 7) {
                Rectangle().fill(Color.secondary.opacity(0.24)).frame(height: 0.6)
                let minutes = alarm ? trip.scheduledMinutes : day.total
                let prefix = alarm ? "Scheduled " : "Total "
                Text(prefix + duration(minutes) + " · " + library.preferences.distance(trip.miles))
                    .font(.caption.weight(.medium)).monospacedDigit().foregroundStyle(.secondary)
                    .lineLimit(1).minimumScaleFactor(0.65).layoutPriority(1)
                Rectangle().fill(Color.secondary.opacity(0.24)).frame(height: 0.6)
            }.padding(.leading, 19)
                .background(alignment: .leading) { connectionLine.padding(.vertical, -12) }
            stop(day.arrival, departing: false)
        }
        .overlay(alignment: .bottomLeading) {
            if phase == .cancelled {
                Text("Saved times and gates are no longer valid.")
                    .font(.caption).foregroundStyle(.secondary)
                    .offset(y: 21)
            }
        }
        .padding(.bottom, phase == .cancelled ? 22 : 0)
    }

    private var connectionLine: some View {
        Rectangle().fill(Color.secondary.opacity(0.27)).frame(width: 1)
            .padding(.leading, 7.5).allowsHitTesting(false).accessibilityHidden(true)
    }

    private func title(_ day: FlightDay) -> String {
        switch phase {
        case .scheduled: return "Gate departure " + trip.description(at: library.now).lowercased()
        case .late: return "Departure " + day.departure.changeText
        case .boarding: return "Boarding"
        case .aloft: return "Lands in " + duration(day.remaining)
        case .landed: return "Arrived " + day.arrival.changeText.lowercased()
        case .cancelled: return "Flight is cancelled"
        case .diverted: return "Flight diverted"
        }
    }

    private func subtitle(_ day: FlightDay) -> String {
        switch phase {
        case .cancelled: return "Contact your airline for rebooking."
        case .diverted: return "Original destination shown. Check with your airline for the new arrival."
        case .aloft:
            let label = trip.hasPosition(at: library.now) ? "In flight" : "Estimated"
            return label + " · " + duration(day.elapsed) + " of " + duration(day.total)
        case .late: return "Previously " + day.departure.clock(hour24: hour24, original: true)
        case .boarding: return day.departure.place
        case .scheduled, .landed:
            return trip.isFriend ? trip.friend + " · " + trip.airline : trip.airline
        }
    }

    private func banner(_ day: FlightDay) -> some View {
        let arriving = phase == .aloft || phase == .landed
        let hasBelt = arriving && !trip.baggage.isEmpty
        let badge = hasBelt ? trip.baggage : arriving ? trip.exitGate : trip.gate
        let symbol = hasBelt ? "suitcase.fill" : arriving ? "airplane.arrival" : "airplane.departure"
        let caption = hasBelt ? "Baggage belt " : arriving ? "Arrival gate " : "Gate "
        return VStack(spacing: 9) {
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(title(day)).font(.system(size: 19, weight: .bold, design: .rounded))
                        .foregroundStyle(alarm ? Color.white : tint)
                        .accessibilityIdentifier("day.status")
                    if phase != .scheduled {
                        Text(subtitle(day)).font(.subheadline)
                            .foregroundStyle(alarm ? Color.white.opacity(0.90) : Color.secondary)
                            .accessibilityIdentifier("day.subtitle")
                    }
                }
                Spacer(minLength: 2)
                if !alarm && !badge.isEmpty {
                    Label(badge, systemImage: symbol)
                        .font(.system(size: 19, weight: .bold, design: .rounded))
                        .lineLimit(1).minimumScaleFactor(0.7)
                        .padding(.vertical, 6).padding(.horizontal, 9)
                        .foregroundStyle(.black).background(Color.runway, in: .rect(cornerRadius: 9))
                        .accessibilityLabel(caption + badge)
                        .accessibilityIdentifier("day.badge")
                }
            }
            if phase == .aloft {
                ProgressView(value: trip.portion(library.now)).tint(.flightGreen)
                    .accessibilityLabel("Time-based flight progress")
                    .accessibilityValue("\(day.elapsed) of \(day.total) minutes elapsed, \(day.remaining) remaining")
                    .accessibilityIdentifier("day.progress")
            }
        }
        .padding(.horizontal, 16).padding(.vertical, 11)
        .background(alarm ? Color(red: 0.81, green: 0.15, blue: 0.12) : tint.opacity(0.07))
        .padding(.horizontal, -16)
    }

    private func stop(_ item: FlightDay.Stop, departing: Bool) -> some View {
        let place = item.airport
        let invalid = phase == .cancelled || (phase == .diverted && !departing)
        let changed = item.change != 0 && !invalid
        let key = departing ? "departure" : "arrival"
        let color = invalid ? Color.secondary : changed && item.change > 0 ? Color.red : Color.flightGreen
        let symbol = departing ? "arrow.up.right.circle.fill" : "arrow.down.right.circle.fill"
        return VStack(alignment: .leading, spacing: 3) {
            HStack(alignment: .firstTextBaseline, spacing: 7) {
                Button { openStation(place) } label: {
                    HStack(alignment: .center, spacing: 7) {
                        Image(systemName: invalid ? "xmark.circle.fill" : symbol)
                            .font(.system(size: 16, weight: .bold))
                            .foregroundStyle(invalid ? Color.red : Color.flightGreen)
                        Text(place.code).font(.system(size: 33, weight: .bold, design: .rounded))
                            .foregroundStyle(Color.primary)
                    }.contentShape(Rectangle())
                }.buttonStyle(.plain)
                    .accessibilityLabel("\(place.city), \(place.code), airport details")
                    .accessibilityIdentifier("airport-" + place.code)
                Spacer(minLength: 2)
                Text(item.clock(hour24: hour24))
                    .font(.system(size: 31, weight: .semibold, design: .rounded))
                    .monospacedDigit().foregroundStyle(color)
                    .lineLimit(1).minimumScaleFactor(0.66)
                    .strikethrough(invalid, color: .red)
                    .accessibilityLabel((invalid ? "Original time, " : "") + item.spoken(hour24: hour24))
                    .accessibilityIdentifier("day." + key)
            }
            HStack(alignment: .top, spacing: 6) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(place.name).lineLimit(1)
                    if !invalid && !item.place.isEmpty {
                        Text(item.place).fontWeight(.medium).lineLimit(2)
                    }
                    if !departing && !invalid && !trip.baggage.isEmpty {
                        Text("Baggage belt " + trip.baggage)
                    }
                }
                Spacer(minLength: 0)
                VStack(alignment: .trailing, spacing: 2) {
                    HStack(spacing: 5) {
                        if changed {
                            Text(item.clock(hour24: hour24, original: true)).strikethrough()
                                .accessibilityIdentifier("day." + key + ".original")
                        }
                        Text(invalid ? (phase == .cancelled ? "Cancelled" : "Diverted") : item.changeText)
                            .fontWeight(.semibold).foregroundStyle(invalid ? Color.red : color)
                            .accessibilityIdentifier("day." + key + ".change")
                    }
                    Text(place.time(item.current, pattern: "EEE d MMM · z"))
                }
                .layoutPriority(1)
            }
            .font(.caption).foregroundStyle(.secondary)
            .padding(.leading, 23)
        }
        .background(alignment: .topLeading) {
            if departing { connectionLine.padding(.top, 30).padding(.bottom, -12) }
            else { connectionLine.frame(height: 21).offset(y: -12) }
        }
    }
}
