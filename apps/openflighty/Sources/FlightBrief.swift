import Foundation

/// A share sheet receives only public strings captured from the current view.
/// The source archive, passenger data, credentials, and filters stay local.
struct FlightBrief: Identifiable, Equatable, Sendable {
    let id = UUID()
    let title: String
    let count: Int
    let text: String

    /// An optional first-use tip at the departure airport. Sharing itself
    /// always opens the preview before any user-initiated system action.
    static func offersTip(for trip: Trip, at date: Date, focus: Airport?, dismissed: Bool) -> Bool {
        !dismissed && !trip.isFriend && trip.phase(at: date) == .scheduled && focus?.code == trip.origin
    }

    init?(visible: [Trip], title: String) {
        guard !visible.isEmpty else { return nil }
        self.title = title
        count = visible.count
        text = visible.map(\.shareText).joined(separator: "\n\n")
    }
}
