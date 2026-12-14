import Foundation

extension Trip {
    var glance: FlightGlance {
        FlightGlance(id: id, number: String(flight.prefix(16)), from: origin, to: destination,
                     fromName: from.name, toName: to.name, originZone: from.zone, destinationZone: to.zone,
                     gate: String(gate.prefix(12)), departure: takeoff, arrival: touchdown, report: refreshed,
                     status: reportedPhase?.rawValue, delayed: delay > 0, sample: source == .example)
    }
}
