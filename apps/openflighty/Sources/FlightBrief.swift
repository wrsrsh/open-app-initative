import Foundation

/// A share sheet receives only public strings captured from the current view.
/// The source archive, passenger data, credentials, and filters stay local.
struct FlightBrief: Identifiable, Equatable, Sendable {
    let id = UUID()
    let title: String
    let count: Int
    let text: String

    init?(visible: [Trip], title: String) {
        guard !visible.isEmpty else { return nil }
        self.title = title
        count = visible.count
        text = visible.map(\.shareText).joined(separator: "\n\n")
    }
}
