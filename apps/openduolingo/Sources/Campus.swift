import SwiftUI

struct Campus: View {
    @ObservedObject var academy: Academy
    @State private var menu = false
    @State private var pick: MiniUnit?
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.colorSchemeContrast) private var contrast
    private var learner: Learner { academy.learner }
    private var unit: MiniUnit { learner.units[learner.track.unlocked] }
    private var completed: Bool { learner.track.completed.count == learner.units.count }

    private var colorHeader: Bool { academy.tab == 2 || !learner.classicMap }
    private var banner: Color {
        if !colorHeader { return .white }
        if academy.tab == 2 {
            return contrast == .increased ? Color(red: 0, green: 0.32, blue: 0.56) :
                Color(red: 0.04, green: 0.57, blue: 0.85)
        }
        return contrast == .increased ? Color(red: 0.09, green: 0.37, blue: 0.12) :
            Color(red: 0.27, green: 0.66, blue: 0.095)
    }

    var body: some View {
        VStack(spacing: 0) {
            if academy.tab == 0 || academy.tab == 2 { top }
            switch academy.tab {
            case 1: review
            case 2: PracticeShelf(academy: academy, banner: banner)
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
    private func savedRound(_ id: Int) -> Round? {
        if let now = learner.round, [.path, .replay].contains(now.mode), now.unit == id { return now }
        return learner.track.pending[id]
    }

    private func resumable(_ id: Int) -> Bool { savedRound(id) != nil }

    private func progressLabel(_ attempt: Round) -> String {
        "\(attempt.correct) of \(Set(attempt.queue).count) correct"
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
                Text(learner.language.flag).font(.title).padding(.horizontal, 6).frame(minWidth: 44, minHeight: 44)
            }.accessibilityLabel(learner.language.rawValue).accessibilityIdentifier("courses")
            Spacer()
            Button { academy.tab = 3 } label: {
                Label("\(learner.streak(now: academy.now))", systemImage: "flame.fill")
                    .foregroundStyle(colorHeader ? Color.white : Color.orange).frame(minWidth: 44, minHeight: 44)
            }.accessibilityLabel("\(learner.streak(now: academy.now)) day streak").accessibilityIdentifier("streak")
            Spacer()
            Label("\(learner.score)", systemImage: "bolt.fill").foregroundStyle(colorHeader ? Color.white : Color.pool)
                .accessibilityLabel("Total XP").accessibilityValue(String(learner.score)).accessibilityIdentifier("xp")
            Spacer()
            Button {
                academy.learner.classicMap.toggle()
                academy.tab = 0
            } label: {
                Image(systemName: learner.classicMap ? "point.topleft.down.to.point.bottomright.curvepath" : "square.grid.2x2.fill")
                    .font(.title2).foregroundStyle(colorHeader ? Color.white : Color.coral).frame(width: 44, height: 44)
            }.accessibilityLabel("Change path layout").accessibilityIdentifier("toggle.path")
        }.font(.system(.headline, design: .rounded, weight: .black))
            .padding(.horizontal, 13).padding(.bottom, 2)
            .background(banner.ignoresSafeArea(edges: .top))
    }

    private var unitBanner: some View {
        VStack(alignment: .leading, spacing: 13) {
            Text("Section 1 · Intro to \(learner.language.rawValue)")
                .font(.system(.subheadline, design: .rounded, weight: .bold))
                .frame(maxWidth: .infinity)
                .multilineTextAlignment(.center)
            Rectangle().fill(.black.opacity(0.12)).frame(height: 1)
            HStack(spacing: 15) {
                VStack(alignment: .leading, spacing: 5) {
                    Text("Unit \(unit.id + 1)").font(.system(.title3, design: .rounded, weight: .black))
                        .accessibilityAddTraits(.isHeader)
                    Text(unit.subtitle).font(.system(.body, design: .rounded, weight: .medium))
                        .fixedSize(horizontal: false, vertical: true)
                    if let resume = savedRound(unit.id) {
                        Text(progressLabel(resume)).font(.subheadline.bold()).accessibilityIdentifier("unit.progress")
                    }
                }
                Spacer(minLength: 0)
                Button { pick = unit } label: {
                    Image(systemName: "book.closed.fill").font(.title2).frame(width: 51, height: 51)
                        .background(.white.opacity(0.13), in: RoundedRectangle(cornerRadius: 15))
                        .overlay(RoundedRectangle(cornerRadius: 15).strokeBorder(Color.black.opacity(0.16), lineWidth: 2))
                }.accessibilityLabel("Lesson overview").accessibilityIdentifier("overview")
            }
            .padding(.horizontal, 18)
            .padding(.bottom, 19)
        }
        .padding(.top, 7)
        .foregroundStyle(.white)
        .background(banner)
    }

    private var trail: some View {
        VStack(spacing: 0) {
            if !typeSize.isAccessibilitySize { unitBanner }
            ScrollView {
                if typeSize.isAccessibilitySize { unitBanner }
                VStack(spacing: 19) {
                    ForEach(learner.units) { item in
                        let n = item.id
                        ZStack {
                            if n == 2 && !typeSize.isAccessibilitySize { Pip(bright: true).frame(width: 113).offset(x: 78).accessibilityHidden(true) }
                            if n == 5 && !typeSize.isAccessibilitySize { Text("🏆").font(.system(size: 65)).offset(x: -80).accessibilityHidden(true) }
                            node(item, tree: false)
                                .overlay(alignment: .top) {
                                    if n == unit.id && !completed {
                                        Text(resumable(n) ? "RESUME" : "START")
                                            .font(.system(.subheadline, design: .rounded, weight: .black))
                                            .foregroundStyle(Color.forest).padding(.horizontal, 14).padding(.vertical, 8)
                                            .background(.white, in: RoundedRectangle(cornerRadius: 11))
                                            .overlay(RoundedRectangle(cornerRadius: 11).stroke(Color.outline, lineWidth: 2))
                                            .fixedSize().offset(y: typeSize.isAccessibilitySize ? -70 : -51).allowsHitTesting(false).accessibilityHidden(true)
                                    }
                                }.offset(x: typeSize.isAccessibilitySize && n == unit.id ? 0 : CGFloat([0, -48, -79, -41, 21, 63][n]))
                        }.frame(maxWidth: .infinity).frame(height: 70)
                            .padding(.top, n == unit.id ? (typeSize.isAccessibilitySize ? 64 : 42) : 0).zIndex(n == unit.id ? 1 : 0)
                    }
                }.padding(.vertical, 23)
            }.accessibilityIdentifier("path")
        }
    }
    private var tree: some View {
        ScrollView {
            VStack(spacing: 23) {
                if !typeSize.isAccessibilitySize {
                    Pip(bright: true).frame(width: 127).rotationEffect(.degrees(-10))
                        .accessibilityHidden(true)
                }
                ForEach([[0], [1,2], [3,4], [5]], id: \.self) { row in
                    HStack(spacing: 28) {
                        ForEach(row, id: \.self) { i in
                            let lesson = learner.units[i]
                            VStack(spacing: 13) {
                                node(lesson, tree: true)
                                Text(lesson.title).font(.system(.subheadline, design: .rounded, weight: .bold))
                                    .multilineTextAlignment(.center).accessibilityHidden(true)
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
        let attempt = savedRound(n)
        let active = n == unit.id && !completed
        let color: Color = locked ? Color(white: 0.92) : done ? .gold : tree ? .pool : .grass
        let dark: Color = locked ? Color(white: 0.78) : done ? .orange : tree ? .blue : .forest
        return Button {
            if locked { academy.notice = "Finish \(unit.title) to continue along the path." }
            else { pick = lesson }
        } label: {
            ZStack {
                Ellipse().fill(dark).offset(y: 7)
                Ellipse().fill(color)
                if tree {
                    VocabularyArt(phraseID: lesson.phrases[0].id)
                        .frame(width: 62, height: 55)
                        .grayscale(locked ? 1 : 0)
                        .opacity(locked ? 0.60 : 1)
                } else {
                    Image(systemName: locked ? "lock.fill" : done ? "checkmark" : "star.fill")
                        .font(.system(size: 32, weight: .black))
                        .foregroundStyle(locked ? Color(white: 0.68) : .white)
                }
            }
            .frame(width: tree ? 73 : 75, height: tree ? 73 : 60)
            .frame(width: 95, height: tree ? 95 : 87)
            .overlay {
                if tree || active || attempt != nil {
                    let fill: Double = attempt?.fill ?? (done ? 1 : 0)
                    ZStack {
                        Circle().stroke(Color.outline, lineWidth: 7)
                        Circle().trim(from: 0, to: CGFloat(fill))
                            .stroke(done && attempt == nil ? Color.gold : Color.grass,
                                    style: StrokeStyle(lineWidth: 7, lineCap: .round))
                            .rotationEffect(.degrees(-90))
                    }
                    .frame(width: tree ? 93 : 89, height: tree ? 93 : 89)
                    .offset(y: 3)
                }
            }
            .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(lesson.title)
        .accessibilityValue(attempt.map { "Resume, " + progressLabel($0) } ?? (locked ? "Locked" : done ? "Completed" : "Available"))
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
