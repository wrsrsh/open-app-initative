import SwiftUI

struct CalendarImport: View {
    @Environment(\.dismiss) var dismiss
    @EnvironmentObject var library: FlightLibrary
    var onSave: (Trip) -> Void
    @State private var demo = true
    @State private var consent = false
    @State private var busy = false
    @State private var problem: String?
    @State private var result: CalendarMatch?
    @State private var selection: Trip?

    private var examples: Bool { library.testing || (demo && library.preferences.sampleMode) }
    var body: some View {
        NavigationStack {
            List {
                if !library.testing && library.preferences.sampleMode {
                    Picker("Calendar", selection: $demo) {
                        Text("Example").tag(true)
                        Text("Apple Calendar").tag(false)
                    }.pickerStyle(.segmented).disabled(busy)
                        .onChange(of: demo) { _, _ in problem = nil; result = nil }
                }
                Section {
                    Label(examples ? "Example calendar" : "Apple Calendar", systemImage: "calendar")
                        .font(.headline)
                    Text(examples ? "Practice with fictional events. Your calendars stay closed." :
                            "Check timed events over the next six months. A title like BA178 JFK → LHR identifies the route.")
                        .font(.subheadline).foregroundStyle(.secondary)
                    Button("Review calendar events", systemImage: "calendar.badge.clock") {
                        problem = nil
                        result = nil
                        if examples { consent = true }
                        else { reviewDeviceEvents() }
                    }.disabled(busy).accessibilityIdentifier("calendar.scan")
                    if busy { ProgressView("Checking event titles…") }
                    if let problem {
                        Text(problem).font(.subheadline).foregroundStyle(.orange)
                            .accessibilityIdentifier("calendar.denied")
                    }
                } footer: { Text("Only flights you review and save are imported. Later calendar edits are not synced.") }
                if let result {
                    Section {
                        Text(result.summary).font(.footnote.weight(.medium)).monospacedDigit()
                            .accessibilityIdentifier("calendar.count")
                        Text("\(library.archive.trips.count) flights in this library")
                            .foregroundStyle(.secondary).font(.subheadline).accessibilityIdentifier("calendar.saved")
                    } header: { Text("Scan results") }
                    Section("Review before saving") {
                        if result.proposals.isEmpty { Text("No new flights found.").foregroundStyle(.secondary) }
                        ForEach(result.proposals) { trip in
                            Button { selection = trip } label: {
                                SearchResultRow(trip: trip)
                            }.accessibilityIdentifier("calendar.review." + trip.flight)
                        }
                    }
                }
            }
            .navigationTitle("Import flights").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }.accessibilityIdentifier("calendar.close")
                }
            }
            .confirmationDialog("Use the example calendar?", isPresented: $consent, titleVisibility: .visible) {
                Button("Allow example access") {
                    result = CalendarMatch(library.exampleEvents, library: library.archive.trips, sample: true)
                }
                Button("Deny example access", role: .destructive) {
                    problem = "Example access denied. No calendar events were read. Try again or enter a flight manually."
                }
            } message: { Text("This exercise uses fictional events only.") }
            .sheet(item: $selection) { trip in
                FlightEditor(initial: trip) { saved in
                    selection = nil
                    onSave(saved)
                }
            }
        }
    }

    private func reviewDeviceEvents() {
        guard !library.testing else { return }
        busy = true
        Task {
            defer { busy = false }
            do {
                let values = try await CalendarReader.upcoming()
                result = CalendarMatch(values, library: library.archive.trips, sample: false)
            } catch {
                problem = "Calendar access is unavailable. Change access in Settings or add a flight manually."
            }
        }
    }
}

struct CalendarExport: View {
    @EnvironmentObject private var library: FlightLibrary
    @Environment(\.dismiss) private var dismiss
    let trip: Trip
    @State private var editor = false
    @State private var saved = false
    @State private var confirm = false
    private var sample: Bool { library.testing || trip.source == .example }
    private var exists: Bool {
        if sample { return library.exampleEvents.contains { $0.candidate(sample: true)?.flightKey == trip.flightKey } }
        return trip.source == .calendar || library.archive.calendarCopies?.contains(trip.flightKey) == true
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Label(trip.flight + "  ·  " + trip.compact, systemImage: "airplane")
                        .font(.headline).accessibilityIdentifier("event.flight")
                    LabeledContent("Departure", value: trip.from.time(trip.departure, pattern: "MMM d, HH:mm z"))
                    LabeledContent("Arrival", value: trip.to.time(trip.arrival, pattern: "MMM d, HH:mm z"))
                } footer: { Text("This is a one-time copy of the saved schedule. Flight changes do not update calendar events.") }
                Section {
                    if saved {
                        Label(sample ? "Saved to example calendar" : "Saved to Calendar", systemImage: "checkmark.circle.fill")
                            .foregroundStyle(Color.flightGreen).accessibilityIdentifier("event.saved")
                    } else if exists {
                        Text("This flight was imported or already exported. Check your calendar before adding another copy.")
                            .font(.subheadline).accessibilityIdentifier("event.duplicate")
                    }
                    if !saved && (!exists || !sample) {
                        Button(sample ? "Save example event" : "Review in Calendar", systemImage: "calendar.badge.plus") {
                            if sample {
                                var items = library.archive.exampleCopies ?? []
                                items.append(FlightEvent(trip))
                                library.archive.exampleCopies = items
                                saved = true
                            } else if exists { confirm = true }
                            else { editor = true }
                        }.accessibilityIdentifier("event.export")
                    }
                } header: { Text(sample ? "Example calendar" : "Apple Calendar") }
                footer: {
                    Text(sample ? "Examples stay inside OpenFlighty. No device calendar will be changed." :
                         "The Calendar editor lets you choose a calendar and review the public itinerary. Passenger details and private notes stay in OpenFlighty.")
                }
            }
            .navigationTitle("Add to Calendar").navigationBarTitleDisplayMode(.inline)
            .toolbar { Button(saved ? "Done" : "Cancel") { dismiss() }.accessibilityIdentifier("event.close") }
            .confirmationDialog("Create another event?", isPresented: $confirm, titleVisibility: .visible) {
                Button("Review another copy") { editor = true }
            }
            .sheet(isPresented: $editor) {
                SaveEvent(trip: trip) {
                    var records = library.archive.calendarCopies ?? []
                    records.insert(trip.flightKey)
                    library.archive.calendarCopies = records
                    saved = true
                }
            }
        }.presentationDetents([.large])
    }
}
