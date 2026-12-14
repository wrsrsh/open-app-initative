import Foundation

/// Personal saved outcomes, never a prediction or a sample of the whole airline.
/// Every scope keeps the same cutoff, attribution and denominator.
struct ArrivalHistory {
    enum Scope: String, CaseIterable {
        case flight, destination, all
    }

    enum Band: String, CaseIterable {
        case early, within14, delay15, delay30, delay45, cancelled, diverted

        var title: String {
            switch self {
            case .early: "Early"
            case .within14: "0–14 min"
            case .delay15: "15–29 min"
            case .delay30: "30–44 min"
            case .delay45: "45+ min"
            case .cancelled: "Cancelled"
            case .diverted: "Diverted"
            }
        }

        fileprivate static func outcome(_ trip: Trip, now: Date) -> Self? {
            switch trip.reportedPhase {
            case .cancelled: return .cancelled
            case .diverted: return .diverted
            case .landed: break
            case nil where trip.source == .example: break
            default: return nil
            }
            // A provider's missing arrival time and a zero adjustment use the same
            // stored value. Neither is evidence of a measured on-time arrival.
            guard trip.touchdown <= now, trip.source != .provider || trip.arrivalDelay != 0 else {
                return nil
            }
            switch trip.arrivalDelay {
            case ..<0: return .early
            case 0..<15: return .within14
            case 15..<30: return .delay15
            case 30..<45: return .delay30
            default: return .delay45
            }
        }
    }

    let start: Date
    let end: Date
    let count: Int
    let omitted: Int
    let lateCount: Int
    let averageLateMinutes: Int?
    private let rows: [Band: [Trip]]

    init(trip: Trip, saved: [Trip], now: Date, scope: Scope) {
        // A fixed, destination-local wall time keeps the range consistent across
        // scope changes and accounts for daylight saving transitions.
        let cutoff = trip.to.calendar.date(byAdding: .day, value: -60, to: now) ?? now
        start = cutoff
        end = now
        let identity = Self.number(trip)
        var classified = [Band: [Trip]]()
        var skipped = 0
        var included = 0
        var late = 0
        var minutes = 0.0
        for item in saved {
            guard item.id != trip.id, !item.isFriend,
                  (item.source == .example) == (trip.source == .example),
                  item.arrival >= cutoff, item.arrival <= now else { continue }
            switch scope {
            case .flight:
                guard !identity.isEmpty, item.origin == trip.origin,
                      item.destination == trip.destination, Self.number(item) == identity else { continue }
            case .destination:
                guard item.destination == trip.destination else { continue }
            case .all: break
            }
            guard let band = Band.outcome(item, now: now) else {
                skipped += 1
                continue
            }
            classified[band, default: []].append(item)
            included += 1
            if band == .delay15 || band == .delay30 || band == .delay45 {
                late += 1
                minutes += Double(item.arrivalDelay)
            }
        }
        rows = classified.mapValues { group in
            group.sorted { lhs, rhs in
                if lhs.arrival != rhs.arrival { return lhs.arrival > rhs.arrival }
                return lhs.id.uuidString < rhs.id.uuidString
            }
        }
        omitted = skipped
        count = included
        lateCount = late
        averageLateMinutes = late == 0 ? nil : Int(exactly: (minutes / Double(late)).rounded())
    }

    private static func number(_ trip: Trip) -> String {
        trip.flight.filter { !$0.isWhitespace }.uppercased()
    }

    func records(in band: Band) -> [Trip] { rows[band] ?? [] }

    func fraction(_ band: Band) -> Double {
        count == 0 ? 0 : Double(records(in: band).count) / Double(count)
    }

    func percent(_ total: Int) -> String {
        guard count > 0 else { return "—" }
        let value = 100 * Double(total) / Double(count)
        if value > 0 && value < 1 { return "<1%" }
        if value > 99 && value < 100 { return ">99%" }
        return "\(Int(value.rounded()))%"
    }
}
