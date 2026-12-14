import SwiftUI

struct Campus: View {
    @ObservedObject var academy: Academy
    @State private var menu = false
    @State private var pick: MiniUnit?
    @Environment(\.dynamicTypeSize) private var typeSize
    private var learner: Learner { academy.learner }
    private var unit: MiniUnit { learner.units[learner.track.unlocked] }
    private var completed: Bool { learner.track.completed.count == learner.units.count }

    var body: some View {
        VStack(spacing: 0) {
            if academy.tab == 0 || academy.tab == 2 { top }
            switch academy.tab {
            case 1: review
            case 2: extras
            case 3: ProfileView(academy: academy)
            default:
                if learner.classicMap { tree }
                else { trail }
            }
            Divider()
            HStack {
                tab(0, "house.fill", "Learn", Color.pool)
                tab(1, "dumbbell.fill", "Review", .purple)
                tab(2, "square.grid.2x2.fill", "Play", Color.grass)
                tab(3, "person.crop.circle.fill", "Profile", .orange)
            }.padding(.horizontal, 15).padding(.vertical, 7)
        }.foregroundStyle(Color.pencil).background(.white)
        .sheet(isPresented: $menu) {
            NavigationStack {
                List(StudyLanguage.allCases) { lang in
                    Button {
                        academy.learner.switchTo(lang)
                        academy.tab = 0
                        menu = false
                    } label: {
                        HStack {
                            Text(lang.flag).font(.title)
                            Text(lang.rawValue).font(.headline)
                            Spacer()
                            Text("\(learner.courses[lang]?.points ?? 0) XP").font(.callout).foregroundStyle(.secondary)
                            if learner.language == lang { Image(systemName: "checkmark") }
                        }.padding(.vertical, 3)
                    }.accessibilityIdentifier("switch." + lang.rawValue)
                }.navigationTitle("Your courses")
            }.presentationDetents([.medium, .large])
        }
        .sheet(item: $pick) { lesson in
            VStack(alignment: .leading, spacing: 12) {
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("LESSON \(lesson.id + 1)").font(.caption.bold()).foregroundStyle(Color.forest)
                        Text(lesson.title).font(.title.bold()).accessibilityIdentifier("unit.title")
                        Text(lesson.subtitle).foregroundStyle(.secondary)
                        HStack(spacing: 7) {
                            ForEach(lesson.phrases.prefix(5)) { phrase in
                                VocabularyArt(phraseID: phrase.id).frame(maxHeight: 59)
                            }
                        }
                        .frame(maxWidth: .infinity, minHeight: 52)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel("Words in this lesson")
                        .accessibilityValue(lesson.phrases.prefix(5).map(\.english).joined(separator: ", "))
                    }
                    .frame(maxWidth: .infinity, alignment: .leading).padding(.top, 7)
                }
                let saved = resumable(lesson.id)
                Button(saved ? "Resume" : learner.track.completed.contains(lesson.id) ? "Practice again" : "Start lesson") {
                    pick = nil
                    academy.show(lesson.id)
                }.buttonStyle(PushStyle()).accessibilityIdentifier("begin")
            }
            .padding(21)
            .presentationDetents(typeSize.isAccessibilitySize ? [.large] : [.height(326), .medium, .large])
            .presentationDragIndicator(.visible)
        }
        .fullScreenCover(item: $academy.activity) { extra in
            PracticePlay(academy: academy, mode: extra)
        }
    }
    private func resumable(_ id: Int) -> Bool {
        if let now = learner.round, [.path, .replay].contains(now.mode), now.unit == id { return true }
        return learner.track.pending[id] != nil
    }
    private func tab(_ n: Int, _ icon: String, _ name: String, _ color: Color) -> some View {
        Button { academy.tab = n } label: {
            Image(systemName: icon).font(.system(size: 26, weight: .bold))
                .foregroundStyle(academy.tab == n ? color : Color(white: 0.69))
                .frame(width: 54, height: 46)
                .background(academy.tab == n ? color.opacity(0.13) : .clear, in: RoundedRectangle(cornerRadius: 15))
                .overlay(RoundedRectangle(cornerRadius: 15).strokeBorder(academy.tab == n ? color.opacity(0.45) : .clear, lineWidth: 2))
                .frame(maxWidth: .infinity).contentShape(Rectangle())
        }.accessibilityLabel(name).accessibilityIdentifier("tab.\(n)")
            .accessibilityAddTraits(academy.tab == n ? .isSelected : [])
    }
    private var top: some View {
        HStack {
            Button { menu = true } label: {
                Text(learner.language.flag).font(.title).padding(.horizontal, 6).frame(minHeight: 44)
            }.accessibilityLabel(learner.language.rawValue).accessibilityIdentifier("courses")
            Spacer()
            Button { academy.tab = 3 } label: {
                Label("\(learner.streak(now: academy.now))", systemImage: "flame.fill").foregroundStyle(.orange)
            }.accessibilityLabel("\(learner.streak(now: academy.now)) day streak").accessibilityIdentifier("streak")
            Spacer()
            Label("\(learner.score)", systemImage: "bolt.fill").foregroundStyle(Color.pool)
                .accessibilityLabel("Total XP").accessibilityValue(String(learner.score)).accessibilityIdentifier("xp")
            Spacer()
            Button {
                academy.learner.classicMap.toggle()
                academy.tab = 0
            } label: {
                Image(systemName: learner.classicMap ? "point.topleft.down.to.point.bottomright.curvepath" : "square.grid.2x2.fill")
                    .font(.title2).foregroundStyle(Color.coral).frame(width: 40, height: 44)
            }.accessibilityLabel("Change path layout").accessibilityIdentifier("toggle.path")
        }.font(.system(.headline, design: .rounded, weight: .black))
            .padding(.horizontal, 13).padding(.bottom, 2)
    }
    private var trail: some View {
        VStack(spacing: 2) {
            HStack(spacing: 18) {
                VStack(alignment: .leading, spacing: 5) {
                    Text("SECTION 1, UNIT \(unit.id + 1)").font(.caption.bold()).foregroundStyle(.white.opacity(0.82))
                    Text(unit.subtitle).font(.system(.title3, design: .rounded, weight: .black))
                }
                Spacer()
                Button { pick = unit } label: {
                    Image(systemName: "book.closed.fill").font(.title2).frame(width: 48, height: 49)
                        .overlay(RoundedRectangle(cornerRadius: 15).strokeBorder(Color.forest.opacity(0.56), lineWidth: 2))
                        .background(RoundedRectangle(cornerRadius: 15).fill(Color.grass).shadow(color: .forest.opacity(0.7), radius: 0, y: 2))
                }.foregroundStyle(.white).accessibilityLabel("Lesson overview").accessibilityIdentifier("overview")
            }.padding(15).foregroundStyle(.white).background(Color.grass, in: RoundedRectangle(cornerRadius: 17))
                .shadow(color: Color.forest.opacity(0.8), radius: 0, y: 4).padding(.horizontal, 13).padding(.bottom, 6)
            ScrollView {
                VStack(spacing: 19) {
                    ForEach(learner.units) { item in
                        let n = item.id
                        ZStack {
                            if n == 2 { Pip(bright: true).frame(width: 113).offset(x: 78) }
                            if n == 5 { Text("🏆").font(.system(size: 65)).offset(x: -80).accessibilityHidden(true) }
                            node(item, tree: false)
                                .overlay(alignment: .top) {
                                    if n == unit.id && !completed {
                                        Text(resumable(n) ? "RESUME" : "START")
                                            .font(.system(.subheadline, design: .rounded, weight: .black))
                                            .foregroundStyle(Color.forest).padding(.horizontal, 14).padding(.vertical, 8)
                                            .background(.white, in: RoundedRectangle(cornerRadius: 11))
                                            .overlay(RoundedRectangle(cornerRadius: 11).stroke(Color.outline, lineWidth: 2))
                                            .fixedSize().offset(y: -42).allowsHitTesting(false)
                                    }
                                }.offset(x: CGFloat([0, -48, -79, -41, 21, 63][n]))
                        }.frame(maxWidth: .infinity).frame(height: 70)
                            .padding(.top, n == unit.id ? 35 : 0).zIndex(n == unit.id ? 1 : 0)
                    }
                }.padding(.vertical, 23)
            }.accessibilityIdentifier("path")
        }
    }
    private var tree: some View {
        ScrollView {
            VStack(spacing: 27) {
                Divider()
                ForEach([[0], [1,2], [3,4], [5]], id: \.self) { row in
                    HStack(spacing: 28) {
                        ForEach(row, id: \.self) { i in
                            let lesson = learner.units[i]
                            VStack(spacing: 10) {
                                node(lesson, tree: true)
                                Text(lesson.title).font(.subheadline.bold())
                            }.frame(maxWidth: 138)
                        }
                    }
                }
                Divider()
            }.padding(18)
        }.accessibilityIdentifier("tree")
    }
    private func node(_ lesson: MiniUnit, tree: Bool) -> some View {
        let n = lesson.id
        let done = learner.track.completed.contains(n)
        let locked = n > learner.track.unlocked
        let color: Color = locked ? Color(white: 0.90) : done ? .gold : tree ? .pool : .grass
        let dark: Color = locked ? Color(white: 0.78) : done ? .orange : tree ? .blue : .forest
        return Button {
            if locked { academy.notice = "Finish \(unit.title) to continue along the path." }
            else { pick = lesson }
        } label: {
            ZStack {
                Ellipse().fill(dark).offset(y: 7)
                Ellipse().fill(color)
                if tree {
                    Text(lesson.phrases[0].symbol).font(.system(size: 38)).grayscale(locked ? 1 : 0)
                } else {
                    Image(systemName: locked ? "lock.fill" : done ? "checkmark" : "star.fill")
                        .font(.system(size: 32, weight: .black))
                        .foregroundStyle(locked ? Color(white: 0.68) : .white)
                }
            }.frame(width: tree ? 82 : 75, height: tree ? 82 : 60)
        }.buttonStyle(.plain).accessibilityLabel(lesson.title).accessibilityValue(locked ? "Locked" : done ? "Completed" : "Available")
            .accessibilityIdentifier("unit.\(n)")
    }

    private var review: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                HStack(spacing: 9) {
                    Text("Your practice").font(.largeTitle.bold()).accessibilityAddTraits(.isHeader)
                    Spacer()
                    Button { menu = true } label: {
                        Text(learner.language.flag).font(.title).frame(width: 48, height: 48)
                    }
                    .accessibilityLabel("Change course, " + learner.language.rawValue)
                    .accessibilityIdentifier("review.courses")
                }
                if !learner.track.words.isEmpty {
                    WordbookPanel(academy: academy)
                    Text("Mistakes").font(.title3.bold()).accessibilityAddTraits(.isHeader)
                }
                let missed = learner.track.missed
                let pending = learner.track.practice?.mode == .review || learner.round?.mode == .review
                VStack(alignment: .leading, spacing: 11) {
                    Image(systemName: "arrow.triangle.2.circlepath").font(.largeTitle).foregroundStyle(.purple)
                    Text(missed.isEmpty && !pending ? "All caught up" : "\(missed.count) to review").font(.title2.bold())
                    Text(missed.isEmpty && !pending ? "Missed lesson prompts will appear here as you learn." : "Get a prompt right during mistake review to move it off this list.")
                    if !missed.isEmpty || pending {
                        Button(pending ? "Resume practice" : "Review mistakes") {
                            if academy.learner.beginReview() { academy.showingLesson = true }
                        }.buttonStyle(PushStyle(color: .purple, dark: .indigo)).accessibilityIdentifier("review")
                    }
                }.frame(maxWidth: .infinity, alignment: .leading).padding()
                    .background(Color.purple.opacity(0.1), in: RoundedRectangle(cornerRadius: 22))
                if !learner.track.hasPlaced {
                    Button {
                        if academy.learner.beginPlacement() { academy.showingLesson = true }
                    } label: { Label("Check your level", systemImage: "safari.fill") }
                        .buttonStyle(ChoiceStyle(selected: false)).accessibilityIdentifier("placement")
                }
                ForEach(missed.sorted(), id: \.self) { n in
                    let f = learner.units[n/10].phrases[n%10]
                    HStack {
                        VocabularyArt(phraseID: f.id).frame(width: 46, height: 40)
                        VStack(alignment: .leading) {
                            Text(f.display).bold()
                            Text(f.english).font(.callout).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Button { academy.speak(f.local) } label: {
                            Image(systemName: "speaker.wave.2.fill").foregroundStyle(Color.pool).frame(width: 46, height: 46)
                        }.accessibilityLabel("Hear " + f.display)
                    }
                    Divider()
                }
            }.padding(18)
        }.onDisappear { academy.quiet() }
    }
    private var extras: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    VStack(alignment: .leading, spacing: 5) {
                        Text("MATH").font(.caption.bold())
                        Text("Number games").font(.title2.bold())
                    }
                    Spacer()
                    Image(systemName: "x.squareroot").font(.system(size: 32, weight: .bold))
                }.padding(19).foregroundStyle(.white)
                    .background(Color.pool, in: RoundedRectangle(cornerRadius: 19))
                    .shadow(color: .blue, radius: 0, y: 4)
                Text("Practice games").font(.title2.bold()).padding(.top, 6)
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 13) {
                    ForEach(Array(ExtraMode.allCases.prefix(4))) { item in
                        playCard(item)
                    }
                }
                Text("Music").font(.title2.bold())
                Button { academy.activity = .music } label: {
                    Label("Name the note", systemImage: "music.note").padding(4)
                    Spacer()
                    Text("\(learner.activityScores[ExtraMode.music.rawValue, default: 0])/5").foregroundStyle(.secondary)
                }.buttonStyle(ChoiceStyle(selected: false)).accessibilityIdentifier("play.music")
            }.padding(.horizontal, 15).padding(.vertical, 6)
        }
    }
    private func playCard(_ item: ExtraMode) -> some View {
        let i = ExtraMode.allCases.firstIndex(of: item) ?? 0
        let color: Color = [Color.pool, .orange, .grass, .purple][i]
        return Button { academy.activity = item } label: {
            VStack(spacing: 9) {
                Image(systemName: item.icon).font(.system(size: 30, weight: .bold))
                    .foregroundStyle(.white).frame(width: 68, height: 65)
                    .background(color, in: RoundedRectangle(cornerRadius: 20))
                    .rotationEffect(.degrees(i.isMultiple(of: 2) ? -8 : 7))
                    .shadow(color: color.opacity(0.3), radius: 0, y: 5)
                Text(item.rawValue).font(.subheadline.bold())
                Text("Best \(learner.activityScores[item.rawValue, default: 0])/5").font(.caption).foregroundStyle(.secondary)
            }.frame(maxWidth: .infinity).padding(.vertical, 7)
        }.buttonStyle(ChoiceStyle(selected: false)).accessibilityIdentifier("play.\(i)")
    }
}

struct ProfileView: View {
    @ObservedObject var academy: Academy
    @State private var busy = false
    private var learner: Learner { academy.learner }
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 19) {
                HStack {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("My progress").font(.largeTitle.bold())
                        Text("\(learner.language.flag) \(learner.language.rawValue)").font(.title3.bold())
                            .accessibilityIdentifier("course.name")
                    }
                    Spacer()
                    Pip(bright: true).frame(width: 76)
                }
                HStack {
                    progress("\(learner.streak(now: academy.now))", "Day streak", .orange)
                    progress("\(learner.score)", "Total XP", .pool)
                    progress("\(learner.track.completed.count)/6", "Lessons", .forest)
                }
                let minutes = learner.seconds(on: academy.now) / 60
                Text("Today’s practice").font(.title3.bold())
                Segments(fraction: min(1, Double(learner.seconds(on: academy.now)) / Double(learner.goal * 60)))
                HStack {
                    Text("\(minutes) of \(learner.goal) min").font(.headline).accessibilityIdentifier("goal.current")
                    Spacer()
                    Menu("Edit goal") {
                        ForEach([5, 10, 15, 20], id: \.self) { t in
                            Button("\(t) min") { academy.learner.profile.goal = t }
                        }
                    }.foregroundStyle(Color.pool).accessibilityIdentifier("edit.goal")
                }
                Divider()
                Toggle("Speak during exercises", isOn: Binding(get: { !learner.muted }, set: {
                    academy.learner.muted = !$0
                    if !$0 { academy.quiet() }
                })).accessibilityIdentifier("speech")
                Toggle("Daily reminder at 6 PM", isOn: Binding(get: { learner.profile.remind }, set: { enabled in
                    busy = true
                    Task {
                        let result = await academy.setReminder(enabled)
                        academy.learner.profile.remind = result
                        busy = false
                        if enabled && !result { academy.notice = "Reminders are off. You can allow them in your device settings." }
                    }
                })).disabled(busy).accessibilityIdentifier("reminder")
                Text("Your courses and activity stay on this device. Reminders are optional.").font(.footnote).foregroundStyle(.secondary)
            }.padding(20)
        }.tint(Color.grass)
    }
    private func progress(_ n: String, _ what: String, _ color: Color) -> some View {
        VStack(spacing: 4) {
            Text(n).font(.title2.bold()).foregroundStyle(color)
            Text(what).font(.caption.bold())
        }.frame(maxWidth: .infinity).padding(.vertical, 15).background(color.opacity(0.12), in: RoundedRectangle(cornerRadius: 16))
    }
}
