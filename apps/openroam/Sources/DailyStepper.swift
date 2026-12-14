import Foundation

enum DailyStepper {
    case previous, next, firstOfNextMonth, lastOfPreviousMonth

    func date(from origin: Date, calendar: Calendar = .current) -> Date {
        let base = calendar.startOfDay(for: origin)
        switch self {
        case .previous: return calendar.date(byAdding: .day, value: -1, to: base) ?? base
        case .next: return calendar.date(byAdding: .day, value: 1, to: base) ?? base
        case .firstOfNextMonth: return calendar.dateInterval(of: .month, for: base)?.end ?? base
        case .lastOfPreviousMonth:
            let month = calendar.dateInterval(of: .month, for: base)?.start ?? base
            return calendar.date(byAdding: .day, value: -1, to: month) ?? base
        }
    }
}
