import Foundation

enum AirportStep: String, CaseIterable, Identifiable, Codable, Sendable {
    case parking = "Parking"
    case rental = "Rental Return"
    case shuttle = "Shuttle"
    case checkin = "Check-in"
    case security = "Security"
    case passport = "Passport Control"
    case lounge = "Lounge"
    case other = "Other"
    case boarding = "Boarding"

    var id: String { rawValue }
    var icon: String {
        switch self {
        case .parking: "parkingsign.circle.fill"
        case .rental: "car.fill"
        case .shuttle: "bus.fill"
        case .checkin: "ticket.fill"
        case .security: "person.crop.rectangle"
        case .passport: "book.closed.fill"
        case .lounge: "cup.and.saucer.fill"
        case .other: "square.grid.2x2.fill"
        case .boarding: "figure.walk"
        }
    }

    var suggestion: Int {
        switch self {
        case .security, .boarding: 30
        case .lounge: 60
        default: 15
        }
    }
}

struct DeparturePlan: Codable, Equatable, Sendable {
    var drive = 0
    var buffer = 0
    var showSteps = false
    var notify = false
    private(set) var extra = 0
    private(set) var steps: [AirportStep:Int] = [.security: 30, .lounge: 60, .boarding: 30]
    var selected: [AirportStep] { AirportStep.allCases.filter { steps[$0] != nil } }
    var airportMinutes: Int { extra + steps.values.reduce(0, +) }
    var total: Int { drive + buffer + airportMinutes }
    func leave(before departure: Date) -> Date {
        departure.addingTimeInterval(-Double(total) * 60)
    }
    func arrive(before departure: Date) -> Date {
        departure.addingTimeInterval(-Double(airportMinutes) * 60)
    }
    func begin(_ step: AirportStep, before departure: Date) -> Date {
        let prior = selected.prefix { $0 != step }.compactMap { steps[$0] }.reduce(0,+)
        return arrive(before: departure).addingTimeInterval(Double(prior) * 60)
    }

    mutating func toggle(_ item: AirportStep) {
        if steps[item] != nil { steps.removeValue(forKey: item) }
        else { steps[item] = item.suggestion }
    }
    mutating func setMinutes(_ minutes: Int, for item: AirportStep) {
        steps[item] = max(0, min(720, minutes))
    }

    /// A total increase reserves extra time. A reduction consumes that reserve
    /// first, then shortens activities proportionally to fit the requested total.
    mutating func setAirportTotal(_ requested: Int) {
        let target = max(0, requested)
        let active = steps.values.reduce(0, +)
        if target >= active { extra = target - active; return }
        extra = 0
        var previous = 0
        var original = 0
        for step in selected {
            original += steps[step] ?? 0
            let through = Int((Double(original) * Double(target) / Double(active)).rounded())
            steps[step] = through - previous
            previous = through
        }
    }
}
