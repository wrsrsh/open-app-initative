import SwiftUI

struct AircraftRegistrationEditor: View {
    @EnvironmentObject private var library: FlightLibrary
    @Environment(\.dismiss) private var dismiss
    private let original: Trip
    @State private var value: String
    @State private var message: String?

    init(trip: Trip) {
        original = trip
        _value = State(initialValue: trip.tail)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack(spacing: 10) {
                        TextField("Registration", text: $value)
                            .font(.title3.monospaced().weight(.medium))
                            .textInputAutocapitalization(.characters).autocorrectionDisabled()
                            .accessibilityIdentifier("registration.field")
                        if !value.isEmpty {
                            Button("Clear", systemImage: "xmark.circle.fill") { value = "" }
                                .buttonStyle(.plain).labelStyle(.iconOnly).foregroundStyle(.secondary)
                                .accessibilityIdentifier("registration.clear")
                        }
                    }
                    if !AircraftAssignment.acceptable(value) {
                        Text("Use letters, digits and hyphens, up to 16 characters.").foregroundStyle(.red)
                    }
                    if let message { Text(message).foregroundStyle(.red) }
                } header: {
                    Text(original.flight + "   ·   " + original.compact)
                } footer: {
                    Text("Leave the field empty if the aircraft hasn’t been assigned. This changes only your saved flight. A later provider report may update the registration.")
                }
            }
            .navigationTitle("Aircraft registration").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        guard var updated = library.trip(original.id) else {
                            message = "This flight is no longer in the library."
                            return
                        }
                        updated.tail = value
                        if library.save(updated) { dismiss() }
                        else {
                            message = library.error ?? "Unable to save this registration."
                            library.error = nil
                        }
                    }
                    .disabled(!AircraftAssignment.acceptable(value))
                    .accessibilityIdentifier("registration.save")
                }
            }
        }.presentationDetents([.medium, .large])
    }
}

struct AircraftMatchSummary: View {
    let assignment: AircraftAssignment
    @EnvironmentObject private var library: FlightLibrary
    private var trip: Trip { assignment.current }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Where’s My Plane?").font(.title3.bold())
            if trip.tail.isEmpty {
                Text("No aircraft registration is saved for this flight.")
                    .foregroundStyle(.secondary).accessibilityIdentifier("aircraft.unassigned")
            } else if assignment.matches.isEmpty {
                Text("No other flight in your library has this registration.")
                    .foregroundStyle(.secondary).accessibilityIdentifier("aircraft.none")
            } else {
                Text("Same registration in your library").font(.caption.weight(.medium)).foregroundStyle(.secondary)
                ForEach(assignment.matches) { flight in
                    NavigationLink {
                        ScrollView {
                            VStack(alignment: .leading, spacing: 16) {
                                Label(flight.flight + "   ·   " + flight.compact, systemImage: "airplane")
                                    .font(.headline)
                                LabeledContent("Registration", value: flight.tail)
                                FlightTimetable(trip: flight)
                            }.padding(18)
                        }
                        .background(Color.flightBackground.ignoresSafeArea())
                        .navigationTitle(flight.route).navigationBarTitleDisplayMode(.inline)
                    } label: {
                        match(flight)
                    }.buttonStyle(.plain)
                        .accessibilityIdentifier("aircraft.match." + flight.flight)
                }
            }
            Divider()
            Text("These library records can’t confirm an inbound flight or its delay. Assignments may change.")
                .font(.footnote).foregroundStyle(.secondary)
        }.font(.subheadline).padding(18).frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.surface, in: RoundedRectangle(cornerRadius: 20))
    }

    private func match(_ item: Trip) -> some View {
        HStack(spacing: 12) {
            VStack(spacing: 3) {
                Circle().stroke(Color.secondary, lineWidth: 1.5).frame(width: 7, height: 7)
                Rectangle().fill(Color.secondary.opacity(0.5)).frame(width: 1, height: 16)
                Circle().fill(Color.secondary).frame(width: 7, height: 7)
            }.accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 6) {
                Text(item.from.city).fontWeight(.semibold)
                Text(item.origin + " · " + item.flight).font(.caption).foregroundStyle(.secondary)
                Text(item.to.city).fontWeight(.semibold)
            }
            Spacer(minLength: 4)
            VStack(alignment: .trailing, spacing: 5) {
                Text(item.source == .example ? "Example" : "Saved flight").font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)
                Text(library.preferences.clock(item.touchdown, at: item.to)).fontWeight(.medium)
                Text(item.to.time(item.touchdown, pattern: "d MMM yyyy")).font(.caption).foregroundStyle(.secondary)
            }
            Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary)
        }.lineLimit(1).minimumScaleFactor(0.72).contentShape(Rectangle())
    }
}
