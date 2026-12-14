import SwiftUI

private struct ClosePage: ToolbarContent {
    @Environment(\.dismiss) private var dismiss
    var body: some ToolbarContent {
        ToolbarItem(placement: .confirmationAction) {
            Button("Done") { dismiss() }.accessibilityIdentifier("done")
        }
    }
}

struct DailyQuestions: View {
    @ObservedObject var orbit: Companion
    @State private var goal = ""
    @State private var editing = false
    @State private var editDay = ""

    var body: some View {
        NavigationStack {
            TimelineView(.everyMinute) { tick in
                let day = SkyDiary.day(tick.date)
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        ZStack(alignment: .bottomLeading) {
                            LinearGradient(colors: [.midnight, .orbit(0x484472)], startPoint: .top, endPoint: .bottom)
                            Circle().fill(Color.pink.opacity(0.4)).blur(radius: 17).offset(x: -87, y: -58)
                            Circle().fill(Color.cyan.opacity(0.36)).blur(radius: 17).offset(x: 93, y: -58)
                            HStack {
                                Text(orbit.diary.name).frame(maxWidth: .infinity)
                                Image(systemName: "sparkles")
                                Text("Mica").frame(maxWidth: .infinity)
                            }.font(.headline).foregroundStyle(.white).padding(.bottom, 28)
                        }.frame(height: 176).clipShape(RoundedRectangle(cornerRadius: 26))
                        Text("Today’s questions").font(.title3.bold())
                        ScrollView(.horizontal) {
                            HStack(spacing: 13) {
                                ForEach(0...2, id: \.self) { i in question(day: day, index: i) }
                            }.scrollTargetLayout()
                        }
                        .scrollTargetBehavior(.viewAligned).scrollIndicators(.hidden)
                        Text("Your intention").font(.title3.bold())
                        Button {
                            editDay = day
                            goal = orbit.diary.intentions[day] ?? ""
                            editing = true
                        } label: {
                            HStack {
                                Image(systemName: "sun.max.fill").foregroundStyle(.orange).font(.title)
                                Text(orbit.diary.intentions[day] ?? "Choose one thing for today")
                                    .multilineTextAlignment(.leading).font(.headline)
                                Spacer()
                                Image(systemName: "pencil")
                            }.padding(18).background(.white, in: RoundedRectangle(cornerRadius: 22))
                        }.accessibilityIdentifier("intention")
                    }.padding(.horizontal, 16)
                }
            }
            .background(Color.ivory)
            .foregroundStyle(Color.midnight)
            .toolbar { ClosePage() }
            .sheet(isPresented: $editing) {
                NavigationStack {
                    Form {
                        Section("Today I’d like to…") {
                            TextField("Intention", text: $goal, axis: .vertical)
                                .lineLimit(2...5).accessibilityIdentifier("intention.text")
                        }
                        Section("Try one") {
                            ForEach(["Go outside before lunch", "Write to an old friend", "Make time for one song"], id: \.self) { suggestion in
                                Button(suggestion) { goal = suggestion }
                            }
                        }
                    }
                    .navigationTitle("Set an intention").navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) { Button("Cancel") { editing = false } }
                        ToolbarItem(placement: .confirmationAction) {
                            Button("Save") {
                                orbit.diary.setIntention(goal, day: editDay)
                                editing = false
                            }.disabled(goal.count > 140).accessibilityIdentifier("intention.save")
                        }
                    }
                }.presentationDetents([.medium, .large])
            }
        }
    }

    private func question(day: String, index: Int) -> some View {
        let id = SkyDiary.prompt(day: day, index: index)
        let answered = orbit.diary.answered(id)
        let skipped = orbit.diary.skipped.contains(id)
        let name = answered ? "Revisit" : skipped ? "Try again" : "Start"
        return VStack(alignment: .leading, spacing: 19) {
            HStack(alignment: .top) {
                Text(SkyDiary.question(day: day, index: index))
                    .font(.system(.title3, design: .serif)).fixedSize(horizontal: false, vertical: true)
                Spacer()
                Image(systemName: answered ? "checkmark.bubble.fill" : "bubble.left.fill")
            }
            Spacer(minLength: 10)
            HStack {
                if !answered && !skipped {
                    Button("Skip") { orbit.diary.skip(id) }.accessibilityIdentifier("skip.\(index)")
                } else {
                    Text(skipped ? "Skipped" : "Answered").font(.footnote)
                }
                Spacer()
                Button { orbit.open(id) } label: {
                    Text(name).font(.headline).foregroundStyle(.white)
                        .padding(.horizontal, 23).padding(.vertical, 12)
                        .background(Color.midnight.opacity(0.78), in: Capsule())
                }.accessibilityLabel(name).accessibilityIdentifier("answer.\(index)")
            }
        }.padding(18).frame(width: 288, alignment: .leading)
            .background(Color.orbit([0xffe0e6, 0xe1e3fe, 0xcde9fa][index]), in: RoundedRectangle(cornerRadius: 22))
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
            .confirmationDialog("Clear messages, memories and intentions?", isPresented: $clear, titleVisibility: .visible) {
                Button("Clear all history", role: .destructive) { orbit.diary.clearHistory() }
                Button("Cancel", role: .cancel) {}
            } message: { Text("Your name and environment will stay the same.") }
            .confirmationDialog("Delete this profile and all its history?", isPresented: $reset, titleVisibility: .visible) {
                Button("Delete profile", role: .destructive) { orbit.endProfile() }
                Button("Cancel", role: .cancel) {}
            }
        }
    }
}
