import SwiftUI

struct FlightDateFinder: View {
    @Environment(\.dismiss) private var dismiss
    let airport: Airport?
    let reference: Date
    @Binding var day: Date
    @State private var input = ""
    @State private var picked: Date
    @FocusState private var typing: Bool

    init(airport: Airport?, reference: Date, day: Binding<Date>) {
        self.airport = airport
        self.reference = reference
        self._day = day
        self._picked = State(initialValue: day.wrappedValue)
    }

    private var parsed: Date? {
        FlightLookup.typedDate(input, from: reference)
    }

    private func use(_ date: Date) {
        day = date
        dismiss()
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    HStack(spacing: 10) {
                        Image(systemName: "calendar").foregroundStyle(.secondary)
                        TextField("Friday, Dec 31 or 9/20/00", text: $input)
                            .autocorrectionDisabled().textInputAutocapitalization(.never)
                            .focused($typing)
                            .submitLabel(.done)
                            .onSubmit { if let parsed { use(parsed) } }
                            .accessibilityIdentifier("lookup.date-input")
                        if !input.isEmpty {
                            Button("Clear", systemImage: "xmark.circle.fill") { input = "" }
                                .labelStyle(.iconOnly).foregroundStyle(.secondary)
                        }
                    }
                    .padding(.horizontal, 14).frame(height: 48)
                    .background(Color.flightBackground, in: RoundedRectangle(cornerRadius: 14))
                    if let parsed {
                        Button { use(parsed) } label: {
                            Label(parsed.formatted(date: .complete, time: .omitted), systemImage: "arrow.right.circle.fill")
                                .font(.body.weight(.medium)).frame(maxWidth: .infinity, alignment: .leading)
                                .padding(15).background(Color.flightBlue.opacity(0.1), in: RoundedRectangle(cornerRadius: 14))
                        }.accessibilityIdentifier("lookup.use-typed-date")
                    } else if !input.isEmpty {
                        Text("Enter a weekday, a month and day, or a complete date such as 12/13/2026.")
                            .font(.footnote).foregroundStyle(.secondary)
                    } else {
                        HStack {
                            ForEach(["Yesterday", "Today", "Tomorrow"], id: \.self) { label in
                                Button(label) {
                                    if let date = FlightLookup.typedDate(label, from: reference) { use(date) }
                                }.buttonStyle(.bordered).font(.subheadline)
                                    .accessibilityIdentifier("lookup.date-" + label)
                            }
                        }
                    }
                    Text(airport.map { "Use the departure date printed for " + $0.city + " (" + $0.code + ")." } ??
                         "Use the local date at your departure airport.")
                        .font(.footnote).foregroundStyle(.secondary)
                    DatePicker("Flight date", selection: $picked, displayedComponents: .date)
                        .datePickerStyle(.graphical)
                        .onChange(of: picked) { _, _ in input = ""; typing = false }
                }.padding(18)
            }.scrollDismissesKeyboard(.immediately)
            .navigationTitle("Departure Date").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { use(parsed ?? picked) }.disabled(!input.isEmpty && parsed == nil)
                }
            }
        }
    }
}

struct SearchResultRow: View {
    @EnvironmentObject private var library: FlightLibrary
    let trip: Trip

    var body: some View {
        let days = FlightLookup.daysToGo(trip, now: library.now)
        HStack(spacing: 11) {
            VStack(spacing: 3) {
                if days == 0 {
                    Image(systemName: "clock.fill").font(.title2).foregroundStyle(Color.flightBlue)
                    Text("Today").font(.system(size: 10, weight: .semibold))
                } else {
                    Text(String(abs(days))).font(.system(size: 28, weight: .medium, design: .rounded))
                        .monospacedDigit().minimumScaleFactor(0.62).lineLimit(1)
                    Text((abs(days) == 1 ? "DAY" : "DAYS") + (days < 0 ? " AGO" : ""))
                        .font(.system(size: 9, weight: .medium)).foregroundStyle(.secondary)
                }
            }.frame(width: 49)
            VStack(alignment: .leading, spacing: 7) {
                HStack(spacing: 5) {
                    AirlineMark(flight: trip.flight)
                    Text(trip.flight).fontWeight(.semibold)
                    Spacer(minLength: 1)
                    Text(trip.from.time(trip.departure, pattern: "EEE, MMM d"))
                }.font(.caption).foregroundStyle(.secondary)
                Text(trip.route).font(.headline)
                HStack(spacing: 5) {
                    clock(trip.from, date: trip.departure, departure: true)
                    Image(systemName: "arrow.right").font(.caption2).foregroundStyle(.tertiary)
                    clock(trip.to, date: trip.arrival, departure: false)
                }.font(.footnote)
            }
            .lineLimit(1).minimumScaleFactor(0.72)
            Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary)
        }
        .padding(.vertical, 5).contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityLabel(trip.airline + " " + trip.flight + ", " + trip.route)
    }

    static func summary(_ trip: Trip) -> String {
        let start = trip.from.time(trip.departure, pattern: "yyyy-MM-dd HH:mm")
        let end = trip.to.time(trip.arrival, pattern: "yyyy-MM-dd HH:mm")
        return "\(trip.origin) \(start), \(trip.destination) \(end), \(duration(trip.scheduledMinutes))"
    }

    private func clock(_ airport: Airport, date: Date, departure: Bool) -> some View {
        HStack(spacing: 3) {
            Image(systemName: departure ? "airplane.departure" : "airplane.arrival")
                .font(.system(size: 10)).foregroundStyle(.secondary)
            Text(airport.code).foregroundStyle(.secondary)
            Text(library.preferences.clock(date, at: airport)).fontWeight(.medium)
        }
    }
}
