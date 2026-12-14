import SwiftUI

struct FlightClockCard: View {
    @EnvironmentObject private var library: FlightLibrary
    let trip: Trip
    let openStation: (Airport) -> Void

    @State private var comparison: FlightDay.Event?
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
                .padding(.vertical, quietStatus ? 10 : 2)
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
        .sheet(item: $comparison) { event in
            FlightClockComparison(trip: trip, event: event)
        }
    }

    private var connectionLine: some View {
        Rectangle().fill(Color.secondary.opacity(0.27)).frame(width: 1)
            .padding(.leading, 7.5).allowsHitTesting(false).accessibilityHidden(true)
    }

    private var quietStatus: Bool { phase == .scheduled || phase == .landed }

    private func title(_ day: FlightDay) -> String {
        switch phase {
        case .scheduled: return "Gate Departure " + departureContext(day)
        case .late: return "Departure " + day.departure.changeText
        case .boarding: return "Boarding"
        case .aloft: return "Lands in " + duration(day.remaining)
        case .landed: return "Arrived " + day.arrival.changeText.lowercased()
        case .cancelled: return "Flight is cancelled"
        case .diverted: return "Flight diverted"
        }
    }

    private func departureContext(_ day: FlightDay) -> String {
        day.departure.countdown(at: library.now) ?? trip.from.time(day.departure.current, pattern: "EEE, MMM d")
    }

    private func status(_ day: FlightDay) -> Text {
        switch phase {
        case .scheduled:
            let when = Text(departureContext(day)).foregroundColor(tint)
            return Text("Gate Departure \(when)")
        case .landed:
            let delta = Text(day.arrival.changeText.lowercased()).foregroundColor(tint)
            return Text("Arrived \(delta)")
        default:
            return Text(title(day))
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
        case .scheduled: return trip.isFriend ? trip.friend + " · " + trip.airline : trip.airline
        case .landed: return duration(day.total) + " · " + library.preferences.distance(trip.miles)
        }
    }

    private func banner(_ day: FlightDay) -> some View {
        let arriving = phase == .aloft || phase == .landed
        let hasBelt = arriving && !trip.baggage.isEmpty
        let badge = hasBelt ? trip.baggage : arriving ? trip.exitGate : trip.gate
        let symbol = hasBelt ? "suitcase.fill" : arriving ? "arrow.down.right" : "arrow.up.right"
        let caption = hasBelt ? "Baggage belt " : arriving ? "Arrival gate " : "Gate "
        return VStack(spacing: 9) {
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 3) {
                    status(day).font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(alarm ? Color.white : quietStatus ? Color.primary : tint)
                        .lineLimit(2).minimumScaleFactor(0.83)
                        .accessibilityLabel(title(day))
                        .accessibilityIdentifier("day.status")
                    if phase != .scheduled {
                        Text(subtitle(day)).font(.subheadline)
                            .foregroundStyle(alarm ? Color.white.opacity(0.90) : Color.secondary)
                            .accessibilityIdentifier("day.subtitle")
                    }
                }
                Spacer(minLength: 2)
                if !alarm && phase != .landed && !badge.isEmpty {
                    HStack(spacing: 5) {
                        Image(systemName: symbol).font(.system(size: 16, weight: .black))
                        Text(badge).font(.system(size: 18, weight: .bold))
                    }
                        .lineLimit(1).minimumScaleFactor(0.7)
                        .padding(.vertical, 6).padding(.horizontal, 8)
                        .foregroundStyle(.black).background(Color.runway, in: .rect(cornerRadius: 4))
                        .accessibilityElement(children: .ignore)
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
        .padding(.horizontal, 18).padding(.vertical, 12)
        .frame(minHeight: phase == .scheduled ? 61 : 0)
        .background(alarm ? Color(red: 0.81, green: 0.15, blue: 0.12) : tint.opacity(quietStatus ? 0.045 : 0.07))
        .overlay(alignment: .top) { Divider().opacity(0.5) }
        .overlay(alignment: .bottom) { Divider().opacity(0.5) }
        .padding(.horizontal, -18)
    }

    private func clock(_ item: FlightDay.Stop) -> Text {
        let value = item.clock(hour24: hour24, original: alarm)
        guard !hour24, let delimiter = value.lastIndex(of: " ") else { return Text(value) }
        let digits = String(value[..<delimiter])
        let period = Text(String(value[value.index(after: delimiter)...])).font(.system(size: 23, weight: .medium))
        return Text("\(digits) \(period)")
    }

    private func stop(_ item: FlightDay.Stop, departing: Bool) -> some View {
        let place = item.airport
        let invalid = alarm
        let changed = item.change != 0 && !invalid
        let interruption = phase == .cancelled ? "Cancelled" : departing ? "Original" : "Diverted"
        let key = departing ? "departure" : "arrival"
        let color = invalid ? Color.secondary : changed && item.change > 0 ? Color.red : Color.flightGreen
        let symbol = departing ? "arrow.up.right.circle.fill" : "arrow.down.right.circle.fill"
        let relative = invalid || phase == .landed ? nil : item.countdown(at: library.now)
        return VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .center, spacing: 7) {
                Button { openStation(place) } label: {
                    HStack(alignment: .center, spacing: 12) {
                        Image(systemName: invalid ? "xmark.circle.fill" : symbol)
                            .font(.system(size: 16, weight: .bold))
                            .foregroundStyle(invalid ? Color.red : phase == .landed ? .secondary : .flightGreen)
                        Text(place.code).font(.system(size: 33, weight: .bold))
                            .foregroundStyle(Color.primary)
                    }.frame(minHeight: 44).contentShape(Rectangle())
                }.buttonStyle(.plain)
                    .accessibilityLabel("\(place.city), \(place.code), airport details")
                    .accessibilityIdentifier("airport-" + place.code)
                Spacer(minLength: 2)
                Button { comparison = departing ? .departure : .arrival } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "globe").font(.caption2.weight(.medium)).foregroundStyle(.tertiary)
                        clock(item)
                            .font(.system(size: 31, weight: .medium))
                            .monospacedDigit().foregroundStyle(phase == .landed ? Color.primary : color)
                            .lineLimit(1).minimumScaleFactor(0.66)
                            .strikethrough(phase == .cancelled || (phase == .diverted && !departing), color: .red)
                    }.frame(minHeight: 44).contentShape(Rectangle())
                }.buttonStyle(.plain)
                    .accessibilityLabel(invalid ? item.originalSpoken(hour24: hour24)
                                                : item.spoken(hour24: hour24) + ", " + item.dateAndZone)
                    .accessibilityHint("Compare this time in both cities, device time and UTC")
                    .accessibilityIdentifier("day." + key)
            }
            HStack(alignment: .top, spacing: 6) {
                VStack(alignment: .leading, spacing: 2) {
                    ViewThatFits(in: .horizontal) {
                        Text(place.name).fixedSize()
                        Text(item.shortName).fixedSize(horizontal: false, vertical: true)
                    }
                    .accessibilityLabel(place.name)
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
                        Text(invalid ? interruption : item.changeText)
                            .fontWeight(.semibold).foregroundStyle(invalid ? Color.red : color)
                            .accessibilityIdentifier("day." + key + ".change")
                    }
                    Text(invalid ? item.scheduledDateAndZone : (relative ?? item.dateAndZone))
                        .accessibilityIdentifier("day." + key + ".context")
                }
                .layoutPriority(1)
            }
            .font(.system(size: 13)).foregroundStyle(.secondary)
            .padding(.leading, 28)
        }
        .background(alignment: .topLeading) {
            if departing { connectionLine.padding(.top, 30).padding(.bottom, -12) }
            else { connectionLine.frame(height: 21).offset(y: -12) }
        }
    }
}
