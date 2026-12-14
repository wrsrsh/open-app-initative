import SwiftUI

struct SetCourse: View {
    enum Page: String {
        case splash, welcome, hello, explain, bridge, language, loading, source, level, response, why, ready, overview
        case routine, time, commitment, reminders, widget, membership, starting, begin
    }
    @ObservedObject var academy: Academy
    @State private var profile: SetupAnswers
    @State private var cursor = 0
    @State private var comparing = false
    @State private var localInfo = false
    @State private var free = false
    @State private var requesting = false
    @State private var check = false
    @Environment(\.accessibilityReduceMotion) private var reduce
    @Environment(\.dynamicTypeSize) private var typeSize

    init(academy: Academy, version: SetupAnswers.Version) {
        self.academy = academy
        _profile = State(initialValue: SetupAnswers(version: version))
    }

    private var stages: [Page] {
        switch profile.version {
        case .journey: [.splash,.welcome,.hello,.explain,.language,.loading,.level,.why,.routine,.time,.commitment,.reminders,.widget,.overview,.membership,.starting,.begin]
        case .classic: [.splash,.welcome,.hello,.explain,.bridge,.language,.loading,.source,.level,.response,.why,.ready,.overview,.time,.reminders,.starting]
        case .short: [.splash,.welcome,.language,.loading,.source,.level,.why,.overview,.time,.reminders,.starting]
        }
    }
    private var page: Page { stages[min(cursor, stages.count - 1)] }
    private var course: String { profile.language?.rawValue ?? "your new language" }
    private var quick: Bool { profile.version == .short }
    private var active: Bool {
        switch page {
        case .language: profile.language != nil
        case .source: profile.discovery != nil
        case .level: profile.knowledge != nil
        case .why: !profile.reasons.isEmpty
        case .time: profile.goal != nil
        case .membership: free
        case .starting: profile.route != nil
        case .reminders: !requesting
        default: true
        }
    }
    private var heading: String {
        switch page {
        case .language: quick ? "I want to learn…" : "What would you like to learn?"
        case .source: "How did you hear about us?"
        case .level: "How much \(course) do you know?"
        case .response: (profile.knowledge ?? 0) == 0 ? "Let’s start at the beginning!" : "We’ll build on what you know."
        case .why: profile.version == .journey ? profile.focus?.response ?? "Why are you learning \(course)?" : "Why are you learning \(course)?"
        case .ready: "Let’s make it part of your day!"
        case .overview: quick ? "Course overview" : "Here’s what we can work on!"
        case .routine: "Let’s set up a learning routine!"
        case .time: quick ? "Pick a goal" : "What’s your daily learning goal?"
        case .commitment: "That’s \((profile.goal ?? 5) * 7) minutes of practice in a week!"
        case .reminders: "Would you like a reminder to practice?"
        case .widget: "Keep a little reminder on your Home Screen."
        case .membership: free ? "Great! You can get started right away." : "How would you like to get started?"
        case .starting: quick ? "Let’s find your level" : "Where would you like to start?"
        case .begin: profile.route == .placement ? "Let’s find your starting point." : "Your first lesson is ready!"
        default: ""
        }
    }
    private func advance() {
        guard active else { return }
        if cursor < stages.count - 1 { cursor += 1 }
        else {
            academy.learner.start(profile)
            academy.showingLesson = academy.learner.round != nil
        }
    }
    private func back() {
        guard cursor > 0 && !requesting else { return }
        cursor -= 1
        if page == .loading { cursor -= 1 }
    }
    var body: some View {
        ZStack {
            Color.white.ignoresSafeArea()
            switch page {
            case .splash: splash
            case .welcome: welcome
            case .hello, .explain, .begin: greeting
            case .bridge:
                VStack {
                    header
                    Spacer()
                    Pip(bright: true).frame(width: 178)
                        .overlay(alignment: .bottom) {
                            Text("📖").font(.system(size: 78)).offset(y: 6)
                        }
                        .accessibilityIdentifier("page.bridge")
                    Spacer()
                    next.padding(.horizontal, 17).padding(.bottom, 13)
                }
            case .loading: building
            default: form
            }
        }
        .foregroundStyle(Color.pencil)
        .animation(reduce ? nil : .easeInOut(duration: 0.22), value: page)
        .alert("Your course stays here", isPresented: $localInfo) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("OpenDuolingo stores the course on this device. If you have already started here, your last course will appear automatically.")
        }
        .sheet(isPresented: $comparing) {
            NavigationStack {
                List(SetupAnswers.Version.allCases, id: \.self) { choice in
                    Button {
                        profile = SetupAnswers(version: choice)
                        comparing = false
                    } label: {
                        HStack {
                            Text(choice.rawValue)
                            Spacer()
                            if choice == profile.version { Image(systemName: "checkmark") }
                        }
                    }.accessibilityIdentifier("version." + choice.rawValue)
                }.navigationTitle("Introduction")
            }.presentationDetents([.medium])
        }
    }

    private var splash: some View {
        Button { advance() } label: {
            ZStack {
                Color.grass.ignoresSafeArea()
                Pip(face: true).frame(width: 155)
                VStack { Spacer(); Text("openduolingo").font(.system(size: 28, weight: .black, design: .rounded)).tracking(-1).foregroundStyle(.white).padding(.bottom, 39) }
            }
        }.buttonStyle(.plain).accessibilityIdentifier("splash")
            .task {
                if academy.study { return }
                try? await Task.sleep(for: .milliseconds(940))
                if !Task.isCancelled && page == .splash { advance() }
            }
    }

    private var welcome: some View {
        VStack(spacing: 11) {
            HStack {
                Spacer()
                Button { comparing = true } label: {
                    Image(systemName: "ellipsis").frame(width: 42, height: 38)
                }.accessibilityLabel("Choose introduction").accessibilityIdentifier("versions")
            }
            Spacer()
            Pip(bright: true).frame(width: 167)
            Text("openduolingo").font(.system(size: 34, weight: .black, design: .rounded))
                .tracking(-1.4).foregroundStyle(Color.grass)
            Text("Practice a little. Learn something new.")
                .font(.system(.title3, design: .rounded)).foregroundStyle(.secondary).multilineTextAlignment(.center)
            Spacer()
            Spacer()
            Button("Get started") { advance() }.buttonStyle(PushStyle()).accessibilityIdentifier("start")
            Button { localInfo = true } label: {
                Text("I ALREADY HAVE A COURSE").frame(maxWidth: .infinity).foregroundStyle(Color.forest)
            }.buttonStyle(ChoiceStyle(selected: false)).accessibilityIdentifier("local")
        }.padding(.horizontal, 18).padding(.bottom, 15)
    }

    private var header: some View {
        HStack(spacing: 12) {
            Button(action: back) {
                Image(systemName: "arrow.left").font(.title2.bold()).foregroundStyle(Color(white: 0.74))
                    .frame(width: 42, height: 45)
            }.accessibilityLabel("Back").accessibilityIdentifier("back")
            if ![.hello,.explain,.bridge,.begin].contains(page) {
                let first = stages.firstIndex(of: .language) ?? 2
                Segments(fraction: Double(max(1,cursor-first+1)) / Double(stages.count-first))
            }
            Spacer(minLength: 0)
        }.padding(.leading, 10).padding(.trailing, 13)
    }
    private var greeting: some View {
        VStack {
            header
            Spacer()
            TalkBox(text: page == .hello ? "Hi! I’m Pip." : page == .explain ?
                    (profile.version == .classic ? "Ready for a new adventure?" : "A few questions, then your first lesson!") : heading,
                    centered: true)
                .padding(.horizontal, 31).accessibilityIdentifier("page." + page.rawValue)
            Pip(bright: page != .hello).frame(width: 147)
            Spacer()
            next.padding(.horizontal, 17).padding(.bottom, 13)
        }
    }
    private var building: some View {
        VStack(spacing: 12) {
            Pip(bright: true).frame(width: 110)
            Text("BUILDING YOUR COURSE").font(.caption.bold()).tracking(1.5).foregroundStyle(.secondary)
            Text("Getting your \(course) lessons ready…").font(.callout)
                .accessibilityIdentifier("building")
            if academy.study { Button("Continue") { advance() }.accessibilityIdentifier("built") }
        }.task {
            guard !academy.study else { return }
            try? await Task.sleep(for: .milliseconds(reduce ? 120 : 1300))
            if !Task.isCancelled && page == .loading { advance() }
        }
    }
    private var next: some View {
        Button(page == .time && profile.version == .journey ? "I’m committed" : "Continue") { advance() }
            .buttonStyle(PushStyle()).disabled(!active).accessibilityIdentifier("continue")
    }
    private var form: some View {
        VStack(spacing: 0) {
            header
            ScrollView {
                VStack(alignment: .leading, spacing: 11) {
                    if quick {
                        Text(heading).font(.system(.title2, design: .rounded, weight: .black))
                            .accessibilityIdentifier("page." + page.rawValue).padding(.top, 15).padding(.bottom, 13)
                    } else {
                        HStack(spacing: 14) {
                            if !typeSize.isAccessibilitySize {
                                Pip(bright: page == .commitment || (page == .why && !profile.reasons.isEmpty))
                                    .frame(width: 96).accessibilityHidden(true)
                            }
                            TalkBox(text: heading)
                                .accessibilityIdentifier("page." + page.rawValue)
                                .accessibilityAddTraits(.isHeader)
                        }.padding(.vertical, 14)
                    }
                    choices
                }.frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 17).padding(.bottom, 14)
            }.id(page)
            Divider()
            VStack(spacing: 4) {
                if page == .reminders {
                    Button("Remind me to practice") {
                        requesting = true
                        Task {
                            profile.remind = await academy.setReminder(true)
                            requesting = false
                            if profile.remind { advance() }
                            else { check = true }
                        }
                    }.buttonStyle(PushStyle()).disabled(requesting).accessibilityIdentifier("remind")
                    Button("NOT NOW") {
                        if profile.remind { Task { _ = await academy.setReminder(false) } }
                        profile.remind = false
                        advance()
                    }.disabled(requesting)
                        .font(.subheadline.bold()).frame(height: 42).accessibilityIdentifier("no.thanks")
                } else if page == .widget {
                    Button("Not now") { advance() }.buttonStyle(PushStyle()).accessibilityIdentifier("no.thanks")
                } else { next }
            }.padding(.horizontal, 17).padding(.vertical, 12)
        }
        .alert("Reminders are off", isPresented: $check) {
            Button("Continue") { advance() }
        } message: { Text("You can practice any time. Notifications are optional.") }
    }


    private func option(_ icon: String, _ title: String, _ selected: Bool, _ id: String,
                        detail: String = "", end: String = "", multiple: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                if !icon.isEmpty {
                    Text(icon).font(.system(size: 32)).frame(width: 42).accessibilityHidden(true)
                }
                VStack(alignment: .leading, spacing: 3) {
                    Text(title).fixedSize(horizontal: false, vertical: true)
                    if !detail.isEmpty {
                        Text(detail).font(.subheadline).foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                Spacer(minLength: 1)
                if !end.isEmpty { Text(end).font(.subheadline.weight(.semibold)).foregroundStyle(.secondary) }
                if multiple {
                    ZStack {
                        RoundedRectangle(cornerRadius: 8)
                            .fill(selected ? Color.pool : .white)
                            .overlay {
                                if !selected {
                                    RoundedRectangle(cornerRadius: 8).strokeBorder(Color.outline, lineWidth: 2.5)
                                }
                            }
                        if selected {
                            Image(systemName: "checkmark").font(.system(size: 15, weight: .heavy)).foregroundStyle(.white)
                        }
                    }.frame(width: 29, height: 29).accessibilityHidden(true)
                }
            }
            .frame(minHeight: 37)
            .multilineTextAlignment(.leading)
        }
        .buttonStyle(IntroductionRow(selected: selected, grouped: grouped))
        .accessibilityHint(multiple ? "Select as many reasons as you like." : "")
        .accessibilityIdentifier(id)
    }

    private var grouped: Bool { quick && [.why, .source, .language].contains(page) }

    @ViewBuilder private func stack<Rows: View>(@ViewBuilder _ rows: () -> Rows) -> some View {
        if grouped {
            VStack(spacing: 0, content: rows)
                .clipShape(RoundedRectangle(cornerRadius: 15))
                .overlay(RoundedRectangle(cornerRadius: 15).strokeBorder(Color.outline, lineWidth: 2).allowsHitTesting(false))
        } else {
            VStack(spacing: 13, content: rows)
        }
    }

    private var sources: [String] {
        if quick {
            return ["Friends or family", "Web search", "App Store", "News or article",
                    "Social media", "Online video", "TV or streaming", "Short videos", "School", "Other"]
        }
        return ["TV or streaming", "Friends or family", "App Store", "Short videos",
                "Online video", "Web search", "News or article", "School", "Podcast", "Other"]
    }
    private var levels: [String] {
        if quick { return ["I know a few words at most", "I can make simple sentences", "I can have a conversation"] }
        let list = ["I’m new to " + course, "I know a few words", "I can use simple sentences", "I can have everyday conversations", "I can discuss most topics"]
        return Array(list.prefix(profile.version == .classic ? 4 : 5))
    }
    private let goals = ["Casual", "Regular", "Serious", "Intense"]
    private let minutes = [5, 10, 15, 20]

    @ViewBuilder private var choices: some View {
        switch page {
        case .language:
            if profile.version == .journey {
                Text("For English speakers").font(.footnote.bold()).foregroundStyle(.secondary).padding(.vertical, 6)
            }
            stack {
                ForEach(StudyLanguage.allCases) { item in
                    option(item.flag, item.rawValue, profile.language == item, "language." + item.rawValue) {
                        profile.choose(item)
                    }
                }
            }
        case .source:
            stack {
                ForEach(sources.indices, id: \.self) { i in
                    option("", sources[i], profile.discovery == sources[i], "source.\(i)") {
                        profile.discovery = sources[i]
                    }
                }
            }
        case .level:
            ForEach(levels.indices, id: \.self) { i in
                Button { profile.knowledge = i } label: {
                    HStack(spacing: 15) {
                        HStack(alignment: .bottom, spacing: 2) {
                            ForEach(levels.indices, id: \.self) { bar in
                                RoundedRectangle(cornerRadius: 1.5)
                                    .fill(bar <= i ? Color.pool : Color.outline)
                                    .frame(width: 5, height: CGFloat(8 + bar * 5))
                            }
                        }.frame(width: 37)
                        Text(levels[i]).multilineTextAlignment(.leading)
                    }
                }.buttonStyle(ChoiceStyle(selected: profile.knowledge == i)).accessibilityIdentifier("level.\(i)")
            }
        case .why:
            stack {
                ForEach(profile.focusOptions.indices, id: \.self) { i in
                    let focus = profile.focusOptions[i]
                    option(focus.icon, quick ? focus.shortTitle : focus.rawValue,
                           profile.reasons.contains(focus.rawValue), "reason.\(i)",
                           multiple: profile.version == .journey) {
                        profile.toggle(focus.rawValue)
                    }
                }
            }
        case .time:
            ForEach(minutes.indices, id: \.self) { i in
                let time = "\(minutes[i]) min / day"
                option("", quick ? goals[i] : time, profile.goal == minutes[i], "goal.\(minutes[i])",
                       end: quick ? time : goals[i]) { profile.goal = minutes[i] }
            }
            HStack {
                Text("🗓️").font(.largeTitle)
                Text("You can change your goal at any time.").font(.subheadline).foregroundStyle(.secondary)
            }.padding()
        case .starting:
            option("📘", "Start from scratch", profile.route == .fresh, "path.start", detail: "Take the first lesson in \(course).") { profile.route = .fresh }
            option("🧭", "Find my level", profile.route == .placement, "path.level", detail: "Answer five questions to find a starting point.") { profile.route = .placement }
        case .overview:
            Text(course + " · " + levels[min(profile.knowledge ?? 0, levels.count - 1)])
                .font(.callout.weight(.bold)).foregroundStyle(Color.forest)
            if quick {
                HStack(spacing: 24) {
                    counter("6", "Lessons", .grass)
                    counter("42", "Prompts", .pool)
                }.padding(.vertical)
            }
            if let focus = profile.focus {
                HStack(alignment: .top, spacing: 13) {
                    Text(focus.icon).font(.title).accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Try this first").font(.headline)
                        Text(focus.tip).font(.callout).fixedSize(horizontal: false, vertical: true)
                            .accessibilityIdentifier("study.tip")
                    }
                }
                .padding(14).frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.shallows, in: RoundedRectangle(cornerRadius: 15))
            }
            fact("💬", "Speak in everyday situations", "Order food and make plans with a friend.")
            fact("🎧", "Listen closely", "Slow down new words or read along.")
            fact("🎯", "Practice what you miss", "Go back over tricky words with a review lesson.")
        case .response, .ready, .routine, .commitment:
            celebration
        case .reminders:
            HStack(spacing: 14) {
                Pip().frame(width: 45)
                VStack(alignment: .leading, spacing: 3) {
                    Text("A moment to practice").bold()
                    Text("Daily at 6 PM").foregroundStyle(.secondary)
                }
                Spacer()
                Image(systemName: "bell.badge.fill").foregroundStyle(Color.pool)
            }.padding().background(Color(white: 0.96), in: RoundedRectangle(cornerRadius: 21)).padding(.top, 28)
            Text("Your device will ask before scheduling. You can switch reminders off later in your profile.")
                .foregroundStyle(.secondary).font(.callout).padding()
        case .widget:
            VStack(spacing: 22) {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text(profile.language?.flag ?? "🌎")
                        Spacer()
                        Text("☕️")
                    }
                    Spacer()
                    Text(MiniUnit.lessons(for: profile.language ?? .french)[0].phrases[0].display).font(.title2.bold())
                    Text("coffee").font(.callout).foregroundStyle(.secondary)
                }.padding(16).frame(width: 149, height: 149)
                    .background(Color.green.opacity(0.14), in: RoundedRectangle(cornerRadius: 25))
                Text("Practice a new word each day. Touch and hold the Home Screen, choose Edit and Add Widget, then find OpenDuolingo.")
                    .font(.callout).multilineTextAlignment(.center).padding(.horizontal, 23)
            }.frame(maxWidth: .infinity).padding(.vertical, 32)
        case .membership:
            fact("🎒", "Six lessons and review", "Practice on this device. No account, ads or subscription needed.")
            option("🌱", "Study for free", free, "free", detail: "Access all seven courses.") { free = true }
        default: EmptyView()
        }
    }
    private var celebration: some View {
        VStack(spacing: 12) {
            Text(page == .commitment ? "🏆" : page == .routine ? "📅" : "🎉").font(.system(size: 87))
            if page == .commitment {
                HStack(spacing: 9) {
                    ForEach(0..<7, id: \.self) { _ in
                        Image(systemName: "checkmark.circle.fill").font(.title2).foregroundStyle(Color.grass)
                    }
                }.accessibilityHidden(true)
                Text("\(profile.goal ?? 5) min a day").font(.title2.bold())
            }
        }.frame(maxWidth: .infinity).padding(.vertical, 55)
    }
    private func counter(_ number: String, _ title: String, _ color: Color) -> some View {
        VStack(spacing: 4) {
            Text(number).font(.largeTitle.bold()).foregroundStyle(color)
            Text(title).font(.callout.bold())
        }.frame(maxWidth: .infinity).padding().background(color.opacity(0.1), in: RoundedRectangle(cornerRadius: 16))
    }
    private func fact(_ icon: String, _ title: String, _ subtitle: String) -> some View {
        HStack(spacing: 16) {
            Text(icon).font(.system(size: 40)).frame(width: 56).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 5) {
                Text(title).font(.headline)
                Text(subtitle).font(.subheadline).foregroundStyle(.secondary)
            }
        }.padding(.vertical, 13)
    }
}

private struct IntroductionRow: ButtonStyle {
    let selected: Bool
    let grouped: Bool

    @ViewBuilder func makeBody(configuration: Configuration) -> some View {
        if grouped {
            configuration.label
                .font(.system(.body, design: .rounded, weight: .bold))
                .foregroundStyle(selected ? Color(red: 0.03, green: 0.42, blue: 0.66) : Color.pencil)
                .padding(.horizontal, 16).padding(.vertical, 12)
                .frame(maxWidth: .infinity, minHeight: 66, alignment: .leading)
                .background(selected ? Color.shallows : configuration.isPressed ? Color.outline.opacity(0.4) : .white)
                .overlay(alignment: .bottom) { Rectangle().fill(Color.outline).frame(height: 1.5) }
                .overlay {
                    if selected {
                        RoundedRectangle(cornerRadius: 10).strokeBorder(Color.pool, lineWidth: 2)
                    }
                }
                .contentShape(Rectangle())
                .accessibilityAddTraits(selected ? .isSelected : [])
        } else {
            ChoiceStyle(selected: selected).makeBody(configuration: configuration)
        }
    }
}
