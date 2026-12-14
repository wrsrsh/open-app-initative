import SwiftUI

private struct ClosePage: ToolbarContent {
    @Environment(\.dismiss) private var dismiss
    var body: some ToolbarContent {
        ToolbarItem(placement: .confirmationAction) {
            Button("Done") { dismiss() }.accessibilityIdentifier("done")
        }
    }
}

struct MemoryShelf: View {
    @ObservedObject var orbit: Companion
    @State private var selected: OrbitNote?
    var body: some View {
        NavigationStack {
            List {
                Section {
                    if orbit.diary.memories.isEmpty {
                        ContentUnavailableView("No memories yet", systemImage: "sparkles",
                            description: Text("Open a message menu and choose Remember to keep a detail here."))
                            .accessibilityIdentifier("memory.empty")
                    }
                    ForEach(orbit.diary.memories) { entry in
                        Button { selected = entry } label: {
                            VStack(alignment: .leading, spacing: 6) {
                                Text(entry.day).font(.caption).foregroundStyle(.secondary)
                                Text(entry.memory ?? "").foregroundStyle(.primary)
                            }
                        }.accessibilityIdentifier("memory.entry")
                    }
                } footer: {
                    Text("Only details you choose appear here. Forgetting a detail keeps the original message in its conversation.")
                }
            }
            .navigationTitle("Memories").toolbar { ClosePage() }
            .sheet(item: $selected) { note in RememberDetail(orbit: orbit, note: note) }
        }
    }
}

struct DaysJournal: View {
    @ObservedObject var orbit: Companion
    private var current: String {
        orbit.diary.selectedDay ?? orbit.diary.daily.first ?? SkyDiary.day()
    }
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    ZStack {
                        MicaValley(habitat: orbit.diary.habitat)
                        Mica(time: 0).frame(width: 166, height: 167)
                    }.frame(height: 185).clipped()
                    if orbit.diary.daily.isEmpty {
                        ContentUnavailableView("A fresh page", systemImage: "book",
                            description: Text("Conversations and intentions collect here by date."))
                    } else {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack {
                                ForEach(orbit.diary.daily, id: \.self) { day in
                                    Button(day) { orbit.diary.selectedDay = day }
                                        .font(.subheadline.weight(.medium))
                                        .padding(12).background(day == current ? Color.midnight : .clear, in: Capsule())
                                        .foregroundStyle(day == current ? .white : Color.midnight)
                                        .accessibilityIdentifier("journal.\(day)")
                                }
                            }.padding(.horizontal, 17)
                        }
                        if let intention = orbit.diary.intentions[current] {
                            Label(intention, systemImage: "sun.max").font(.headline)
                                .padding(.horizontal, 23).accessibilityIdentifier("journal.intention")
                        }
                        ForEach(orbit.diary.notes.filter { $0.day == current }) { entry in
                            Button { orbit.open(entry.thread) } label: {
                                VStack(alignment: .leading, spacing: 9) {
                                    Text(SkyDiary.label(entry.thread)).font(.caption.bold()).foregroundStyle(.secondary)
                                    Text(entry.isPrivate ? "Private entry" : entry.text).font(.system(.title3, design: .serif))
                                    if !entry.isPrivate && !entry.reply.isEmpty {
                                        Text(entry.reply).font(.system(.body, design: .serif)).foregroundStyle(.secondary)
                                    }
                                    Label("Open conversation", systemImage: entry.isPrivate ? "lock" : "arrow.up.right")
                                        .font(.footnote.bold()).padding(.top, 5)
                                }.multilineTextAlignment(.leading).frame(maxWidth: .infinity, alignment: .leading)
                                    .padding(.horizontal, 23).padding(.vertical, 6)
                            }.accessibilityIdentifier("journal.entry")
                            Divider().padding(.horizontal, 21)
                        }
                    }
                }
            }
            .background(Color.ivory).foregroundStyle(Color.midnight)
            .navigationTitle("Journal").navigationBarTitleDisplayMode(.inline).toolbar { ClosePage() }
        }
    }
}

struct OrbitSettings: View {
    @ObservedObject var orbit: Companion
    @State private var clear = false
    @State private var reset = false
    var body: some View {
        NavigationStack {
            Form {
                Section("Environment") {
                    ForEach(Habitat.allCases) { place in
                        Button {
                            orbit.diary.habitat = place
                        } label: {
                            HStack {
                                MicaValley(habitat: place).frame(width: 52, height: 44)
                                    .clipShape(RoundedRectangle(cornerRadius: 9))
                                Text(place.rawValue).foregroundStyle(.primary)
                                Spacer()
                                if orbit.diary.habitat == place { Image(systemName: "checkmark") }
                            }
                        }.accessibilityIdentifier("habitat." + place.rawValue)
                            .accessibilityAddTraits(orbit.diary.habitat == place ? .isSelected : [])
                    }
                }
                Section {
                    Toggle("Speak replies in Talk", isOn: $orbit.diary.voiceReplies).accessibilityIdentifier("voice.replies")
                } footer: {
                    Text("Mica uses a small library of local prompts. Voice mode only works with on-device transcription. Review the transcript before sending.")
                }
                Section {
                    Button("Clear history", role: .destructive) { clear = true }.accessibilityIdentifier("history")
                    Button("Remove this profile", role: .destructive) { reset = true }.accessibilityIdentifier("profile.remove")
                } footer: {
                    Text("This profile and its messages live on this device. OpenTolan does not send SMS or connect to an online account.")
                }
            }
            .navigationTitle("Settings").toolbar { ClosePage() }
            .alert("Clear messages, memories and intentions?", isPresented: $clear) {
                Button("Clear all history", role: .destructive) { orbit.diary.clearHistory() }
                Button("Cancel", role: .cancel) {}
            } message: { Text("Your name and environment will stay the same.") }
            .alert("Delete this profile and all its history?", isPresented: $reset) {
                Button("Delete profile", role: .destructive) { orbit.endProfile() }
                Button("Cancel", role: .cancel) {}
            }
        }
    }
}
