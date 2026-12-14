import SwiftUI

struct ReminderPreview: View {
    @EnvironmentObject private var library: FlightLibrary
    @State private var tier = "Basics"
    @State private var permission = true
    @State private var lead = 90
    @State private var changed = false
    @State private var sampleID = UUID()
    @State private var removed = false

    private var trip: Trip {
        var example = RouteExample.samples(library.now)[1]
        example.id = sampleID
        example.alertLevel = tier
        if changed {
            example.gate = "B16"
            example.delay = 25
            example.arrivalDelay = 20
            example.friend = "Taylor"
        }
        return example
    }

    var body: some View {
        let flight = trip
        let rows = permission && !removed
            ? FlightReminder.pending(for: flight, lead: lead, now: library.now, plan: nil, includeSample: true) : []
        List {
            Section {
                Text("Example · " + flight.flight + " · " + flight.compact).font(.headline)
                Picker("Tier", selection: $tier) {
                    ForEach(["Off","Basics","All"], id: \.self) { Text($0) }
                }.pickerStyle(.segmented)
                Picker("Before departure", selection: $lead) {
                    ForEach([15,30,60,90,120,180], id: \.self) { Text(duration($0)).tag($0) }
                }
                Picker("Example access", selection: $permission) {
                    Text("Allowed").tag(true)
                    Text("Denied").tag(false)
                }.pickerStyle(.segmented)
            } footer: {
                Text("This preview uses a fictional flight. It never requests device access or schedules real alerts.")
            }
            Section {
                Text("\(rows.count) pending").font(.headline).accessibilityIdentifier("reminder.count")
                HStack(spacing: 12) {
                    Button(changed ? "Reset sample" : "Change gate, time and traveler") {
                        changed.toggle()
                    }
                    .disabled(removed).accessibilityIdentifier("reminder.edit")
                    Spacer(minLength: 0)
                    Button(removed ? "Restore" : "Remove") { removed.toggle() }
                        .accessibilityLabel(removed ? "Restore sample" : "Remove sample from preview")
                        .accessibilityIdentifier("reminder.remove")
                }.buttonStyle(.bordered).font(.subheadline.weight(.medium))
                if !permission {
                    Text("Notifications are disabled in this preview. On a device, enable alerts in Settings, then retry.")
                        .accessibilityIdentifier("reminder.denied")
                }
                ForEach(Array(rows.enumerated()), id: \.offset) { index, reminder in
                    VStack(alignment: .leading, spacing: 5) {
                        Text(reminder.title).font(.subheadline.bold())
                        Text(reminder.text).font(.subheadline).accessibilityIdentifier("reminder.body.\(index)")
                        Text(reminder.date.formatted(date: .abbreviated, time: .shortened))
                            .font(.caption).foregroundStyle(.secondary)
                    }
                }
            } header: { Text("Proposed reminders") } footer: {
                Text("Device reminders follow saved departure and arrival estimates. They do not receive operational push updates from an airline.")
            }
        }
        .navigationTitle("Reminder preview").navigationBarTitleDisplayMode(.inline)
    }
}
