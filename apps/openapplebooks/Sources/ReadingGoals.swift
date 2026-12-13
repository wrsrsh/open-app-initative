import SwiftUI

struct GoalsView: View {
    var body: some View {
        ScrollView { GoalsSummary().padding(.vertical, 25) }
            .navigationTitle("Reading Goals").navigationBarTitleDisplayMode(.inline)
    }
}

private struct GoalArc: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.addArc(center: CGPoint(x: rect.midX, y: rect.maxY), radius: min(rect.height, rect.width / 2),
                    startAngle: .degrees(180), endAngle: .degrees(360), clockwise: false)
        return path
    }
}

struct GoalsSummary: View {
    var compact = false
    @Environment(Bookshelf.self) private var shelf
    @State private var editing: Goal?
    @State private var streakInfo = false
    @State private var achievement = false
    @State private var adjustAfterSharing = false
    private enum Goal: Int, Identifiable {
        case minutes, books
        var id: Int { rawValue }
    }
    private var progress: Double { min(1, Double(shelf.today) / Double(shelf.data.minutesGoal * 60)) }
    private let blue = Color(rgb: 0x009FDB)
    private var week: [Date] {
        let calendar = Calendar.current
        let start = calendar.dateInterval(of: .weekOfYear, for: .now)?.start ?? .now
        return (0..<7).compactMap { calendar.date(byAdding: .day, value: $0, to: start) }
    }
    private var streak: Int {
        let calendar = Calendar.current
        var days = 0
        var cursor = progress == 1 ? Date.now : calendar.date(byAdding: .day, value: -1, to: .now) ?? .now
        while shelf.hasReachedGoal(on: cursor) {
            days += 1
            guard let previous = calendar.date(byAdding: .day, value: -1, to: cursor) else { break }
            cursor = previous
        }
        return days
    }

    var body: some View {
        VStack(spacing: 0) {
            Text("Reading Goals").font(.system(.title2, design: .serif, weight: .bold))
            Text("Read every day, see your stats soar, and finish more books.")
                .font(.body).multilineTextAlignment(.center).foregroundStyle(.secondary).padding(.top, 3)
            Button {
                if progress >= 1 { achievement = true }
                else { editing = .minutes }
            } label: {
                ZStack(alignment: .bottom) {
                    GoalArc().stroke(.quaternary, style: StrokeStyle(lineWidth: 8, lineCap: .round))
                    GoalArc().trim(from: 0, to: progress).stroke(blue, style: StrokeStyle(lineWidth: 8, lineCap: .round))
                    VStack(spacing: 0) {
                        Text("Today’s Reading").font(.system(.headline, design: .serif))
                        if progress >= 1 {
                            Image(systemName: "checkmark.circle.fill").font(.system(size: 48))
                                .foregroundStyle(blue).padding(.vertical, 8)
                            Text("\(shelf.today / 60) \(shelf.today / 60 == 1 ? "minute" : "minutes")").font(.subheadline)
                        } else {
                            Text(clockString(Double(shelf.today))).font(.system(size: 69, weight: .regular, design: .serif))
                                .lineLimit(1).minimumScaleFactor(0.6).padding(.horizontal, 20)
                            HStack(spacing: 4) {
                                Text("of your \(shelf.data.minutesGoal)-minute goal").font(.subheadline)
                                Image(systemName: "chevron.right").font(.caption.bold()).foregroundStyle(.tertiary)
                            }
                        }
                    }.offset(y: 8)
                }.aspectRatio(2, contentMode: .fit).padding(.horizontal, 10).padding(.top, 29)
            }.buttonStyle(.plain).accessibilityIdentifier("books.dailyGoal")
                .accessibilityLabel("Today’s Reading")
                .accessibilityValue("\(shelf.today / 60) of \(shelf.data.minutesGoal) minutes")
            if progress >= 1 {
                Button("Adjust Goal") { editing = .minutes }.font(.subheadline.weight(.medium)).padding(.top, 17)
                    .accessibilityIdentifier("books.adjustGoal")
            }
            if let recent = shelf.recent.first(where: { shelf.state($0).completed == nil }) {
                Button { shelf.open(recent) } label: {
                    VStack(spacing: 1) {
                        Text(recent.kind == .audio ? "Keep Listening" : "Keep Reading").font(.headline)
                        Text(recent.title).font(.caption).lineLimit(1).opacity(0.76)
                    }
                    .foregroundStyle(Color(.systemBackground)).padding(.vertical, 10)
                    .frame(maxWidth: .infinity).background(.primary, in: Capsule())
                }.padding(.top, progress >= 1 ? 18 : 39)
            } else {
                Button { shelf.tab = .store } label: {
                    Text("Explore the Book Store").font(.headline)
                        .foregroundStyle(Color(.systemBackground)).frame(maxWidth: .infinity, minHeight: 50)
                        .background(Color.primary, in: Capsule())
                }.padding(.top, 39)
            }
            if compact {
                NavigationLink("See Reading Goals", value: Destination.goals)
                    .font(.subheadline).padding(.top, 17)
                    .accessibilityIdentifier("home.allGoals")
            } else {
                detailedGoals
            }
        }
        .frame(maxWidth: .infinity).padding(.horizontal, 31)
        .sheet(item: $editing) { goal in
            @Bindable var shelf = shelf
            let daily = Binding<Int>(get: { shelf.data.minutesGoal }, set: { shelf.updateDailyGoal($0) })
            GoalPicker(minutes: goal == .minutes,
                       selected: goal == .minutes ? daily : $shelf.data.booksGoal)
        }
        .sheet(isPresented: $streakInfo) {
            AchievementPage(streak: shelf.longestStreak, minutes: shelf.today / 60)
        }
        .sheet(isPresented: $achievement, onDismiss: {
            if adjustAfterSharing { editing = .minutes; adjustAfterSharing = false }
        }) {
            AchievementPage(streak: nil, minutes: shelf.today / 60) {
                adjustAfterSharing = true
                achievement = false
            }
        }
    }

    private var detailedGoals: some View {
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                ForEach(week, id: \.self) { date in
                    let key = shelf.dayKey(date)
                    let portion = Double(shelf.data.dailyTime[key] ?? 0) / Double(shelf.targetMinutes(for: key) * 60)
                    let today = Calendar.current.isDateInToday(date)
                    ZStack {
                        Circle().stroke(.quaternary, lineWidth: 2)
                        if portion >= 1 { Circle().fill(blue) }
                        Circle().trim(from: 0, to: min(1, portion)).stroke(blue, lineWidth: 2).rotationEffect(.degrees(-90))
                        Text(date, format: .dateTime.weekday(.narrow)).font(.caption.bold())
                            .foregroundStyle(portion >= 1 ? Color.white : today ? .primary : .secondary)
                    }.frame(width: 28, height: 28).frame(maxWidth: .infinity)
                        .accessibilityElement().accessibilityLabel(date.formatted(date: .complete, time: .omitted))
                        .accessibilityValue(portion >= 1 ? "Goal reached" : "\(Int(portion * 100)) percent")
                }
            }.padding(.top, 29)
            Button { streakInfo = true } label: {
                HStack(spacing: 4) {
                    Text(streak == 0 ? "Start a new streak" : "\(streak)-day streak")
                    Image(systemName: "chevron.right").font(.caption).foregroundStyle(.secondary)
                }
            }.padding(.top, 12).accessibilityIdentifier("books.streak")
                .accessibilityValue("\(streak)")
            Text("Read for \(shelf.data.minutesGoal) minutes a day.").foregroundStyle(.secondary).font(.subheadline)
            Divider().padding(.vertical, 26)
            Text("Books Read This Year").font(.system(.headline, design: .serif))
            HStack(spacing: 12) {
                ForEach(0..<min(shelf.data.booksGoal, 3), id: \.self) { index in
                    if index < shelf.thisYear.count {
                        Cover(book: shelf.thisYear[index], width: 85)
                    } else {
                        RoundedRectangle(cornerRadius: 5).stroke(.tertiary, style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
                            .frame(width: 85, height: 126)
                            .overlay { Text("\(index + 1)").font(.title).foregroundStyle(.tertiary) }
                    }
                }
            }.padding(.vertical, 24)
            Button { editing = .books } label: {
                HStack(spacing: 4) {
                    Text("\(shelf.thisYear.count) of \(shelf.data.booksGoal) books")
                    Image(systemName: "chevron.right").font(.caption.bold()).foregroundStyle(.tertiary)
                }
            }.accessibilityIdentifier("books.yearGoal")
            ShareLink(item: "I’ve read \(shelf.thisYear.count) books this year and \(clockString(Double(shelf.today))) today.") {
                Label("Share", systemImage: "square.and.arrow.up")
            }.buttonStyle(.bordered).buttonBorderShape(.capsule).padding(.top, 24)
        }
    }
}

private struct GoalPicker: View {
    let minutes: Bool
    @Binding var selected: Int
    @State private var draft = 5
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Picker("Adjust Goal", selection: $draft) {
                ForEach(1..<(minutes ? 181 : 101), id: \.self) { index in
                    Text("\(index) \(minutes ? (index == 1 ? "minute" : "minutes") : (index == 1 ? "book" : "books"))")
                }
            }.pickerStyle(.wheel)
                .navigationTitle(minutes ? "Daily Reading Goal" : "Yearly Reading Goal")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { CloseButton() }
                    ToolbarItem(placement: .confirmationAction) { Button("Done") { selected = draft; dismiss() } }
                }
        }
        .onAppear { draft = selected }
        .presentationDetents([.height(282)])
    }
}

private struct AchievementPage: View {
    let streak: Int?
    let minutes: Int
    var adjust: (() -> Void)? = nil
    private let blue = Color(rgb: 0x36A5DA)
    private var amount: String {
        if let streak { return "\(streak) \(streak == 1 ? "Day" : "Days")" }
        return "\(minutes) \(minutes == 1 ? "minute" : "minutes")"
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 7) {
                Spacer()
                Circle().fill(blue).frame(width: 163, height: 163)
                    .overlay {
                        if let streak {
                            Text(String(streak)).font(.system(size: 82, weight: .bold, design: .serif))
                                .minimumScaleFactor(0.45).lineLimit(1).padding(13).foregroundStyle(.white)
                        } else {
                            Image(systemName: "checkmark").font(.system(size: 82, weight: .bold)).foregroundStyle(.white)
                        }
                    }.accessibilityHidden(true).padding(.bottom, 20)
                Text(streak == nil ? "Daily Goal Achieved" : "Longest Reading Streak").bookHeading()
                Text(amount).font(.title3).foregroundStyle(blue)
                Text(streak == nil ? "You’ve reached your daily reading goal. Keep it up!" : "Reach your goal each day to extend your record.")
                    .font(.subheadline).multilineTextAlignment(.center).padding(.horizontal, 15)
                Spacer()
                Spacer()
                ShareLink(item: streak == nil ? "I read for \(amount) today." : "My longest reading streak is \(amount).") {
                    Text("SHARE").font(.subheadline.bold()).foregroundStyle(Color(.systemBackground))
                        .frame(maxWidth: .infinity, minHeight: 48).background(Color.primary, in: Capsule())
                }
                if let adjust { Button("ADJUST GOAL", action: adjust).font(.subheadline.bold()).frame(height: 44) }
            }.padding(.horizontal, 40).padding(.bottom, 30)
            .toolbar { ToolbarItem(placement: .topBarTrailing) { CloseButton() } }
        }
    }
}
