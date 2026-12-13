import SwiftUI

struct PersonalCheck: Codable, Identifiable {
    let id: UUID
    let date: Date
    let kind: String
    let responses: [Int]

    var amount: Double {
        Double(responses.reduce(0, +)) / Double(max(1, responses.count * 3))
    }
}

struct ProfileView: View {
    @EnvironmentObject private var store: PracticeStore
    @State private var checkSheet = false
    @State private var display: String = "Stress"
    private var journal: Journal { store.journal }
    private var fullName: String {
        let text = [journal.name, journal.lastName].filter { !$0.isEmpty }.joined(separator: " ")
        return text.isEmpty ? journal.localLabel ?? "Your profile" : text
    }
    private var average: Int {
        guard !journal.sessions.isEmpty else { return 0 }
        return Int((Double(journal.sessions.reduce(0) { $0 + $1.seconds }) / 60 / Double(journal.sessions.count)).rounded())
    }
    private var checks: [PersonalCheck] { journal.stressChecks.filter { $0.kind == display } }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                ZStack(alignment: .top) {
                    SkyArt(.profile).frame(height: 136)
                    VStack(spacing: 5) {
                        Button { store.open(.edit) } label: {
                            Avatar().frame(width: 66, height: 66)
                                .overlay(Circle().stroke(.white, lineWidth: 6))
                        }.buttonStyle(.plain).accessibilityLabel("Edit profile picture").accessibilityIdentifier("profile-avatar")
                        Text(fullName).font(.display(29)).tracking(-0.8).multilineTextAlignment(.center)
                            .padding(.top, 11).accessibilityIdentifier("profile-name").accessibilityAddTraits(.isHeader)
                        Text("Joined in \(journal.joined.formatted(.dateTime.month(.wide).year()))")
                            .font(.display(14, weight: .regular)).foregroundStyle(.secondary)
                    }.padding(.top, 58).padding(.horizontal, 14)
                }.padding(.horizontal, -24)

                SectionHeading("Stats").padding(.top, 34)
                VStack(alignment: .leading, spacing: 19) {
                    stat("hourglass", color: .zest, value: plural(average, "minute"), label: "Average session length")
                    stat("clock.fill", color: .action, value: plural(journal.minutes, "minute"), label: "Total session time")
                    stat("diamond.fill", color: Color(hex: 0x008043), value: plural(journal.sessions.count, "session"), label: "Sessions completed")
                }.padding(17).frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.milk, in: .rect(cornerRadius: 17)).padding(.top, 13)
                SectionHeading("Run Streak").padding(.top, 30).padding(.bottom, 11)
                HStack(spacing: 13) {
                    ZStack {
                        Image(systemName: "diamond.fill").font(.system(size: 52)).foregroundStyle(Color(hex: 0x00774b))
                        Image(systemName: "sparkle").font(.system(size: 40)).foregroundStyle(.yellow).offset(y: -24)
                        Image(systemName: "arrow.up").font(.system(size: 29, weight: .heavy)).foregroundStyle(.white)
                    }.frame(width: 62, height: 82).opacity(journal.showStreak ? 1 : 0.23).accessibilityHidden(true)
                    if journal.showStreak && journal.streak > 0 {
                        Text(plural(journal.streak, "day")).font(.display(31)).accessibilityIdentifier("profile-streak")
                    } else {
                        Text(journal.showStreak ? "Start with a few minutes today to get your streak going." : "Come back to your practice whenever it feels right.")
                            .font(.display(15, weight: .regular)).lineSpacing(4).foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 0)
                    SymbolButton(journal.showStreak ? "eye.fill" : "eye.slash.fill", journal.showStreak ? "Hide run streak" : "Show run streak", filled: false) {
                        store.journal.showStreak.toggle()
                    }.accessibilityIdentifier("toggle-streak")
                }.padding(.trailing, -10)
                SectionHeading("My Progress").padding(.top, 27).padding(.bottom, 15)
                if journal.firstReflection {
                    firstPrompt
                } else {
                    chart
                }
                SectionHeading("Connected apps").padding(.top, 31).padding(.bottom, 13)
                Button { store.open(.device) } label: {
                    HStack(spacing: 13) {
                        Image(systemName: "heart.fill").foregroundStyle(.pink)
                            .frame(width: 40, height: 40).background(.white, in: .rect(cornerRadius: 8))
                        Text("Apple Health").font(.display(15))
                        Spacer()
                        Text(journal.sleepNudges == true ? "Manage" : "Connect").font(.display(14)).padding(.horizontal, 15).padding(.vertical, 9)
                            .background(.white, in: Capsule())
                    }.padding(13).background(Color.milk, in: .rect(cornerRadius: 14))
                }.buttonStyle(.plain).accessibilityIdentifier("profile-devices")
                SectionHeading("Activity History").padding(.top, 30).padding(.bottom, 13)
                if let monthly = journal.monthlyReview {
                    let period = Calendar.current.dateInterval(of: monthly ? .month : .weekOfYear, for: Date())
                    let count = journal.sessions.filter { period?.contains($0.date) == true }.count
                    Text("\(plural(count, "session")) this \(monthly ? "month" : "week")")
                        .font(.display(14, weight: .regular)).foregroundStyle(.secondary).padding(.bottom, 12)
                }
                if journal.sessions.isEmpty {
                    Text("Complete a session to see it here.").font(.display(15, weight: .regular)).foregroundStyle(.secondary)
                } else {
                    VStack(spacing: 13) {
                        ForEach(journal.sessions.prefix(3)) { record in
                            if let item = Library.find(record.practiceID) { CompactActivity(item: item) }
                        }
                    }
                }
                OutlineButton("View full history") { store.open(.history) }.padding(.top, 14)
                    .accessibilityIdentifier("profile-history")
                LinkRow("text.book.closed", "Reflection history") { store.open(.reflections) }.padding(.top, 16)
                LinkRow("heart", "Favorites") { store.open(.shelf(.favorites)) }
                LinkRow("arrow.down.to.line", "Downloads") { store.open(.offline) }
                SectionHeading("Guest Pass").padding(.top, 20).padding(.bottom, 12)
                Button { store.open(.pass) } label: {
                    ZStack(alignment: .topLeading) {
                        SkyArt(.course).frame(height: 190)
                        Text("Invite a friend to try a session.").font(.display(17)).padding(20)
                    }.clipShape(.rect(cornerRadius: 16))
                }.buttonStyle(.plain).accessibilityIdentifier("profile-pass")
            }.padding(.horizontal, 24).padding(.bottom, 35)
        }.ignoresSafeArea(edges: .top)
            .overlay(alignment: .topTrailing) {
                SymbolButton("gearshape", "Settings") { store.open(.settings) }
                    .accessibilityIdentifier("profile-settings").padding(.trailing, 14).padding(.top, 3)
            }
            .sheet(isPresented: $checkSheet) {
                VStack(spacing: 16) {
                    Text("Which check-in would you like to complete?").font(.display(20)).multilineTextAlignment(.center)
                    ForEach(["Anxiety", "Stress"], id: \.self) { kind in
                        Button {
                            checkSheet = false
                            display = kind
                            store.open(.checkInForm(kind))
                        } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 5) {
                                    Text("\(kind) Check-In").font(.display(17))
                                    Text(kind == "Stress" ? "10 questions" : "7 questions").font(.display(14, weight: .regular))
                                    Text("Start check-in").font(.display(13)).foregroundStyle(.white)
                                        .padding(9).background(Color.action, in: Capsule()).padding(.top, 5)
                                }
                                Spacer()
                                Artwork(kind == "Stress" ? .orbit : .blossom).frame(width: 82, height: 82).clipShape(Circle())
                            }.padding(16).background(kind == "Stress" ? Color(hex: 0xffadc2) : Color(hex: 0xffad07), in: .rect(cornerRadius: 14))
                        }.buttonStyle(.plain).accessibilityIdentifier("checkin-" + kind)
                    }
                }.padding(24).presentationDetents([.height(424), .large]).presentationDragIndicator(.visible)
            }
    }

    private func stat(_ symbol: String, color: Color, value: String, label: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: symbol).font(.system(size: 32, weight: .bold))
                .frame(width: 34, height: 34).foregroundStyle(color).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(value).font(.display(17))
                Text(label).font(.display(14, weight: .regular)).foregroundStyle(.secondary)
            }
        }.accessibilityElement(children: .combine)
    }

    private func plural(_ n: Int, _ unit: String) -> String { "\(n) \(unit)" + (n == 1 ? "" : "s") }

    private var firstPrompt: some View {
        VStack(alignment: .leading, spacing: 13) {
            SkyArt(.course).frame(height: 91).padding(.horizontal, -20).padding(.top, -17)
            Text("Track how things are going").font(.display(19))
            Text("Reflect on your mood and the pace of your day. Your entries are for you, without scores or diagnoses.")
                .font(.display(15, weight: .regular)).lineSpacing(4)
            HStack(spacing: 9) {
                PrimaryButton("Start check-in") { checkSheet = true }.accessibilityIdentifier("profile-checkin")
                Button("Skip for now") { store.journal.firstReflection = false }
                    .buttonStyle(.plain).font(.display(15)).frame(maxWidth: .infinity, minHeight: 54)
                    .background(.white, in: Capsule())
            }
        }.padding(.horizontal, 20).padding(.vertical, 18)
            .background(Color(hex: 0xffd000)).clipShape(.rect(cornerRadius: 17))
    }

    private var chart: some View {
        VStack(alignment: .leading, spacing: 17) {
            HStack {
                ForEach(["Stress", "Anxiety"], id: \.self) { name in
                    Button { display = name } label: {
                        Text(name.lowercased()).font(.display(14, weight: .medium))
                            .foregroundStyle(display == name ? .white : Color.ink)
                            .padding(.horizontal, 14).padding(.vertical, 8)
                            .background(display == name ? Color.ink : .milk, in: Capsule())
                    }.buttonStyle(.plain).accessibilityIdentifier("trend-" + name)
                }
            }
            HStack(spacing: 12) {
                ForEach(0..<5, id: \.self) { index in
                    let date = Calendar.current.date(byAdding: .month, value: index - 4, to: Date()) ?? Date()
                    let amount = checks.first { Calendar.current.isDate($0.date, equalTo: date, toGranularity: .month) }?.amount
                    VStack(spacing: 10) {
                        GeometryReader { proxy in
                            Capsule().fill(Color.milk)
                                .overlay(alignment: .bottom) {
                                    if let amount {
                                        Capsule().fill(display == "Stress" ? Color.cyan : .yellow)
                                            .frame(height: max(6, proxy.size.height * amount))
                                    }
                                }
                        }.frame(height: 139)
                        Text(date.formatted(.dateTime.month(.abbreviated))).font(.display(12, weight: .regular))
                    }.accessibilityElement(children: .ignore)
                        .accessibilityLabel(date.formatted(.dateTime.month(.wide).year()))
                        .accessibilityValue(amount.map { "\(Int(($0 * 100).rounded())) percent of scale" } ?? "No check-in")
                }
            }
            Text("Each bar shows the frequency you selected at your latest check-in that month.")
                .font(.display(14, weight: .regular)).foregroundStyle(.secondary)
            PrimaryButton("Check in") { checkSheet = true }.accessibilityIdentifier("profile-checkin")
        }
    }
}

struct CompactActivity: View {
    @EnvironmentObject private var store: PracticeStore
    let item: Practice
    var body: some View {
        Button { store.open(.detail(item)) } label: {
            HStack(spacing: 12) {
                Artwork(item.art).frame(width: 83, height: 57).clipShape(.rect(cornerRadius: 7))
                VStack(alignment: .leading, spacing: 5) {
                    Text(item.title).font(.display(15)).multilineTextAlignment(.leading)
                    Label(item.detail, systemImage: item.kind.symbol).font(.display(12, weight: .regular))
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").font(.system(size: 14, weight: .semibold))
            }.contentShape(Rectangle())
        }.buttonStyle(.plain).accessibilityIdentifier("row-" + item.id)
    }
}

struct HistoryView: View {
    @EnvironmentObject private var store: PracticeStore
    @State private var confirmClear = false
    private var groups: [Date: [Completion]] {
        Dictionary(grouping: store.journal.sessions) { Calendar.current.startOfDay(for: $0.date) }
    }

    var body: some View {
        VStack(spacing: 0) {
            TopBar(title: "My Activity History")
            Divider()
            ScrollView {
                VStack(alignment: .leading, spacing: 17) {
                    if groups.isEmpty {
                        EmptyShelf(art: .hill, title: "A fresh start", message: "Your completed sessions will appear here.")
                    } else {
                        ForEach(groups.keys.sorted(by: >), id: \.self) { date in
                            Text(date.formatted(.dateTime.month(.wide).day().year())).font(.display(16))
                            ForEach(groups[date] ?? []) { completion in
                                if let item = Library.find(completion.practiceID) {
                                    CompactActivity(item: item)
                                }
                            }
                        }
                        OutlineButton("Clear activity history") { confirmClear = true }
                            .confirmationDialog("Clear activity history?", isPresented: $confirmClear, titleVisibility: .visible) {
                                Button("Clear history", role: .destructive) {
                                    store.journal.sessions = []
                                    store.journal.activeCourse = nil
                                }
                            } message: { Text("This clears your stats, streak, and course progress.") }
                    }
                }.padding(24)
            }
        }
    }
}

struct CheckForm: View {
    @EnvironmentObject private var store: PracticeStore
    let kind: String
    @State private var index = 0
    @State private var answers: [Int: Int] = [:]
    @State private var saved = false
    private var prompts: [String] {
        let first = ["How often did your thoughts feel busy?", "How often did something take more energy than you expected?",
                     "How often did plans feel uncertain?", "How often did a task keep coming back to mind?",
                     "How often did a change of plans feel difficult?", "How often did you find it hard to switch off?",
                     "How often did a worry take up more space than you wanted?"]
        return kind == "Stress" ? first + ["How often did you feel pressed for time?", "How often did you wish for a longer break?",
                                             "How often did you bring work into your downtime?"] : first
    }
    private let options = ["Nearly every day", "More than half the days", "Several days", "Not at all"]

    var body: some View {
        if saved {
            VStack(spacing: 18) {
                Spacer()
                Artwork(.sunrise).frame(width: 156, height: 156).clipShape(Circle())
                Text("Check-in saved").font(.display(27))
                Text("You can see your responses over time in My Progress. This is a personal reflection, without any clinical interpretation.")
                    .font(.display(17, weight: .regular)).lineSpacing(4).multilineTextAlignment(.center)
                Spacer()
                PrimaryButton("Done") { store.back() }.accessibilityIdentifier("checkin-done")
            }.padding(24)
        } else {
            VStack(spacing: 0) {
                HStack(spacing: 25) {
                    SymbolButton("chevron.left", "Previous", filled: false) { if index == 0 { store.back() } else { index -= 1 } }
                    ProgressView(value: Double(index+1), total: Double(prompts.count)).tint(Color(hex: 0x078445))
                    SymbolButton("xmark", "Close", filled: false) { store.back() }.accessibilityIdentifier("checkin-close")
                }.padding(.horizontal, 12)
                ScrollView {
                    VStack(spacing: 12) {
                        Text("Think back over the last two weeks.\n\(prompts[index])")
                            .font(.display(23)).lineSpacing(3).multilineTextAlignment(.center).frame(minHeight: 165)
                            .padding(.bottom, 26).accessibilityIdentifier("checkin-question")
                        ForEach(0..<options.count, id: \.self) { i in
                            ChoiceRow(title: options[i], selected: answers[index] == 3-i) { answers[index] = 3-i }
                                .accessibilityIdentifier("answer-" + String(i))
                        }
                    }.padding(24)
                }
                PrimaryButton(index == prompts.count - 1 ? "Save" : "Next") {
                    if index + 1 < prompts.count { index += 1 }
                    else {
                        let responses = prompts.indices.compactMap { answers[$0] }
                        let record = PersonalCheck(id: UUID(), date: Date(), kind: kind, responses: responses)
                        store.journal.stressChecks.insert(record, at: 0)
                        store.journal.firstReflection = false
                        saved = true
                    }
                }.disabled(answers[index] == nil).accessibilityIdentifier("checkin-next")
                    .padding(.horizontal,24).padding(.vertical, 14)
            }
        }
    }
}

struct MoodFace: View {
    let index: Int
    var body: some View {
        Circle().fill([Color(hex: 0x7775b9), .cyan, .sunshine, .zest, Color(hex: 0xff8fa0)][index])
            .overlay {
                Canvas { ctx, size in
                    let s = size.width
                    for x in [0.32, 0.62] {
                        ctx.fill(Path(ellipseIn: CGRect(x: s*x, y: s*0.34, width: s*0.07, height: s*0.10)), with: .color(.ink))
                    }
                    var line = Path()
                    line.move(to: CGPoint(x: s*0.28, y: s*0.62))
                    line.addQuadCurve(to: CGPoint(x: s*0.72, y: s*0.62), control: CGPoint(x: s*0.50, y: s*(0.62 + Double(index-2)*0.12)))
                    ctx.stroke(line, with: .color(.ink), style: StrokeStyle(lineWidth: s*0.045, lineCap: .round))
                }
            }.accessibilityLabel(Reflection.labels[index])
    }
}

struct CheckInView: View {
    @EnvironmentObject private var store: PracticeStore
    @State private var mood: Int?
    @State private var text = ""
    var body: some View {
        Page("How are you feeling?") {
            HStack(spacing: 6) {
                ForEach(0..<5) { i in
                    Button { mood = i } label: {
                        MoodFace(index: i).padding(5)
                            .overlay { if i == mood { Circle().stroke(Color.ink, lineWidth: 2) } }
                    }.buttonStyle(.plain).accessibilityIdentifier("mood-" + String(i))
                }
            }
            if let mood { Text(Reflection.labels[mood]).font(.display(20)) }
            TextField("Add a note (optional)", text: $text, axis: .vertical)
                .font(.display(16, weight: .regular)).lineLimit(4...8).padding(16)
                .background(Color.milk, in: .rect(cornerRadius: 15)).accessibilityIdentifier("note")
            Text("Your note is saved on this device.").font(.display(14, weight: .regular)).foregroundStyle(.secondary)
            PrimaryButton("Save check-in") {
                guard let mood else { return }
                store.journal.reflections.insert(Reflection(id: UUID(), date: Date(), mood: mood, note: text), at: 0)
                store.back()
            }.disabled(mood == nil).accessibilityIdentifier("mood-save")
        }
    }
}
