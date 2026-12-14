import SwiftUI

/// Destinations are handed to the parent after the reports page closes.
/// Tapping the selected Passport button returns to its cover and period.
enum PassportDestination: String {
    case personal, friends, passport, search, profile
}

struct PassportDestinations: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    let select: (PassportDestination) -> Void

    var body: some View {
        HStack(spacing: 11) {
            HStack(spacing: 0) {
                destination(.personal, "My Flights", image: "airplane.circle.fill")
                destination(.friends, "Friends", image: "person.2.fill")
                destination(.passport, "Passport", image: "book.closed.fill")
            }
            .padding(5)
            .background(.regularMaterial, in: Capsule())
            .overlay(Capsule().stroke(Color.primary.opacity(0.10), lineWidth: 0.5))
            Button { select(.search) } label: {
                Image(systemName: "magnifyingglass").font(.title2.weight(.semibold))
                    .frame(width: 59, height: 59)
                    .background(.regularMaterial, in: Circle())
                    .overlay(Circle().stroke(Color.primary.opacity(0.10), lineWidth: 0.5))
                    .contentShape(Circle())
            }
            .accessibilityIdentifier("reports.go.search").accessibilityLabel("Search flights")
        }
        .buttonStyle(.plain)
        .shadow(color: .black.opacity(0.11), radius: 8, y: 3)
        .frame(maxWidth: 470)
        .padding(.horizontal, 16).padding(.bottom, 6)
    }

    private func destination(_ route: PassportDestination, _ title: String, image: String) -> some View {
        let selected = route == .passport
        return Button { select(route) } label: {
            VStack(spacing: 2) {
                Image(systemName: image).font(.system(size: 20, weight: .semibold))
                if !typeSize.isAccessibilitySize {
                    Text(title).font(.system(size: 11, weight: .semibold, design: .rounded))
                        .lineLimit(1).minimumScaleFactor(0.79)
                }
            }
            .foregroundStyle(selected ? Color.blue : Color.primary)
            .frame(maxWidth: .infinity, minHeight: 49)
            .background(Color.secondary.opacity(selected ? 0.12 : 0), in: Capsule())
            .contentShape(Rectangle())
        }
        .accessibilityIdentifier("reports.go." + route.rawValue)
        .accessibilityLabel(title)
        .accessibilityHint(selected ? "Return to the Passport cover" : "Open " + title)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}
