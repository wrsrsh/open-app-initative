import SwiftUI

struct GateTimeEditor: View {
    @Environment(\.dismiss) private var dismiss
    @Binding private var trip: Trip
    @State private var entry: GateTimeInput

    init(trip: Binding<Trip>) {
        self._trip = trip
        self._entry = State(initialValue: GateTimeInput(trip.wrappedValue))
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    line(trip.from, departure: true, input: $entry.departure)
                    line(trip.to, departure: false, input: $entry.arrival)
                } header: {
                    Text("Local times")
                } footer: {
                    Text("Use 24-hour time, such as 2026-12-13 16:35. Enter just 16:35 to keep the original date on that line.")
                }
                Section {
                    switch entry.assessment {
                    case .failure(let issue):
                        Label(issue.message, systemImage: "exclamationmark.circle.fill")
                            .font(.subheadline).foregroundStyle(.red)
                            .accessibilityIdentifier("gate-time.error")
                    case .success(let updated):
                        LabeledContent("Elapsed time", value: duration(updated.scheduledMinutes))
                            .accessibilityIdentifier("gate-time.elapsed")
                        Text(updated.from.time(updated.departure, pattern: "EEE, MMM d · HH:mm z") +
                            " → " + updated.to.time(updated.arrival, pattern: "EEE, MMM d · HH:mm z"))
                            .font(.footnote).foregroundStyle(.secondary)
                    }
                }
            }
            .scrollDismissesKeyboard(.immediately)
            .navigationTitle("Enter times").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Apply") {
                        if case .success(let updated) = entry.assessment {
                            trip = updated
                            dismiss()
                        }
                    }.disabled((try? entry.assessment.get()) == nil)
                        .accessibilityIdentifier("gate-time.apply")
                }
            }
        }
    }

    private func line(_ airport: Airport, departure: Bool, input: Binding<String>) -> some View {
        let code = departure ? "departure" : "arrival"
        let date = departure ? trip.departure : trip.arrival
        return VStack(alignment: .leading, spacing: 8) {
            Label((departure ? "Depart " : "Arrive ") + airport.code + "  ·  " + airport.city,
                  systemImage: departure ? "airplane.departure" : "airplane.arrival")
                .font(.subheadline.weight(.medium)).foregroundStyle(.secondary)
            HStack {
                TextField(airport.time(date, pattern: "yyyy-MM-dd HH:mm"), text: input)
                    .font(.body.monospacedDigit()).autocorrectionDisabled()
                    .textInputAutocapitalization(.never).submitLabel(.done)
                    .accessibilityIdentifier("gate-time." + code)
                if !input.wrappedValue.isEmpty {
                    Button("Clear", systemImage: "xmark.circle.fill") { input.wrappedValue = "" }
                        .buttonStyle(.plain).labelStyle(.iconOnly).foregroundStyle(.secondary)
                        .accessibilityLabel("Clear " + code)
                        .accessibilityIdentifier("gate-time.clear." + code)
                }
            }
        }.padding(.vertical, 5)
    }
}
