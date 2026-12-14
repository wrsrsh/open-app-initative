import SwiftUI

struct SeriesPreview: View {
    @EnvironmentObject private var planner: Planner
    @Environment(\.dismiss) private var dismiss
    @State private var confirmSkip = false

    let id: UUID
    let change: () -> Void

    private var current: Todo? { planner.book.todos.first { $0.id == id && $0.active && $0.rule != .never } }

    var body: some View {
        NavigationStack {
            Group {
                if let current {
                    schedule(current)
                } else {
                    ContentUnavailableView("No repeating to-do", systemImage: "repeat")
                }
            }
            .navigationTitle("Repeating To-Do")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }.accessibilityIdentifier("series.done")
                }
            }
        }
    }

    private func schedule(_ item: Todo) -> some View {
        let preview = item.upcomingOccurrences(after: planner.today, count: 6)
        let active = Todo.Occurrence(start: item.start ?? planner.today, deadline: item.deadline, reminder: item.reminder)
        let skip = planner.book.canSkipOccurrence(item) && !preview.isEmpty
        return List {
            Section {
                VStack(alignment: .leading, spacing: 7) {
                    Label(item.title, systemImage: "repeat.circle.fill")
                        .font(.headline).foregroundStyle(ThingsColor.blue)
                    dateRow(active, key: "series.current")
                }.padding(.vertical, 5)
                Button(action: change) {
                    HStack {
                        Text("Change Repeat")
                        Spacer()
                        Text(item.rule.rawValue).foregroundStyle(.secondary)
                        Image(systemName: "chevron.right").font(.caption).foregroundStyle(.tertiary)
                    }
                    .contentShape(Rectangle())
                }
                .accessibilityIdentifier("series.edit")
                if skip {
                    Button("Skip This Occurrence", systemImage: "forward.end") { confirmSkip = true }
                        .accessibilityIdentifier("series.skip")
                }
            } header: {
                Text("Current")
            } footer: {
                if !skip {
                    Text("A later to-do is already on your list. Open it to manage future dates.")
                }
            }

            if skip {
                Section {
                    ForEach(preview.indices, id: \.self) { index in
                        dateRow(preview[index], key: "series.next." + String(index))
                    }
                } header: {
                    Text("Next dates")
                } footer: {
                    Text("Only the current to-do is scheduled. Completing or skipping it creates the next occurrence.")
                }
            }
        }
        .alert("Skip this occurrence?", isPresented: $confirmSkip) {
            Button("Skip", role: .destructive) {
                var advanced = false
                let saved = planner.edit { advanced = $0.skipOccurrence(item.id, now: planner.today) }
                if saved && advanced { dismiss() }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            if let next = preview.first {
                let date = next.start.formatted(date: .long, time: .omitted)
                Text("Move “\(item.title)” to \(date) without adding it to the Logbook. Its checklist will reset.")
            }
        }
    }

    private func dateRow(_ value: Todo.Occurrence, key: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(value.start.formatted(date: .complete, time: .omitted))
                .font(.body)
                .accessibilityIdentifier(key)
            if let reminder = value.reminder {
                Label(reminder.formatted(date: .omitted, time: .shortened), systemImage: "bell.fill")
                    .font(.subheadline).foregroundStyle(.secondary)
            }
            if let deadline = value.deadline {
                Label(deadline.formatted(date: .abbreviated, time: .omitted), systemImage: "flag.fill")
                    .font(.subheadline).foregroundStyle(ThingsColor.flag)
            }
        }
        .padding(.vertical, 3)
    }
}
