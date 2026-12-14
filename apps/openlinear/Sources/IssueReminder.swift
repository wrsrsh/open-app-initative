import SwiftUI

/// These reminders move from Snoozed to the local Priority Inbox.
struct IssueReminderEditor: View {
    @EnvironmentObject private var desk: LinearDesk
    @Environment(\.dismiss) private var dismiss
    let issue: LinearIssue
    let existing: Date?
    let finish: (String) -> Void
    @State private var opened: Date
    @State private var scheduled: Date
    @State private var removing = false
    @State private var problem = false

    init(issue: LinearIssue, existing: Date?, finish: @escaping (String) -> Void) {
        let now = Date()
        self.issue = issue
        self.existing = existing
        self.finish = finish
        _opened = State(initialValue: now)
        _scheduled = State(initialValue: existing ?? ReminderPreset.hour.date(after: now))
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(issue.code).font(.caption.weight(.medium)).foregroundStyle(.secondary)
                        Text(issue.title).font(.headline).lineLimit(3)
                    }.padding(.vertical, 4)
                    DatePicker("When", selection: $scheduled, in: opened...)
                        .accessibilityIdentifier("reminder.date")
                } footer: {
                    Text("Find this reminder in Snoozed. It moves to your Priority Inbox at the chosen time.")
                }
                Section("Quick choices") {
                    ForEach(ReminderPreset.allCases) { choice in
                        let value = choice.date(after: opened)
                        Button {
                            scheduled = value
                        } label: {
                            HStack(spacing: 12) {
                                Text(choice.rawValue).foregroundStyle(.primary)
                                Spacer(minLength: 0)
                                Text(value.formatted(date: choice == .hour ? .omitted : .abbreviated, time: .shortened))
                                    .font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.trailing)
                                if value == scheduled { Image(systemName: "checkmark").foregroundStyle(LinearColor.violet) }
                            }
                            .frame(minHeight: 36)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(value == scheduled ? .isSelected : [])
                        .accessibilityIdentifier("reminder." + choice.id)
                    }
                }
                if existing != nil {
                    Section {
                        Button("Remove reminder", role: .destructive) { removing = true }
                            .accessibilityIdentifier("reminder.remove")
                    }
                }
            }
            .navigationTitle(existing == nil ? "Remind me" : "Edit reminder")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }.accessibilityIdentifier("reminder.cancel")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save(scheduled) }
                        .disabled(scheduled == existing)
                        .accessibilityIdentifier("reminder.save")
                }
            }
            .alert("Remove this reminder?", isPresented: $removing) {
                Button("Remove", role: .destructive) { save(nil) }
                Button("Cancel", role: .cancel) {}
            }
            .alert("This reminder could not be changed", isPresented: $problem) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("The time has passed or the issue is no longer available. Pick a future time or reopen the issue.")
            }
        }
    }

    private func save(_ when: Date?) {
        var accepted = false
        guard desk.change({ accepted = $0.setReminder(for: issue.id, on: when) }) else { return }
        if accepted {
            finish(when == nil ? "Reminder removed" : existing == nil ? "Reminder saved" : "Reminder updated")
        } else { problem = true }
    }
}
