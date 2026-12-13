import SwiftUI

@main
struct OpenHeadspaceApp: App {
    @StateObject private var store = PracticeStore()

    var body: some Scene {
        WindowGroup {
            WelcomeRoot()
                .environmentObject(store)
                .font(.display(16, weight: .regular))
                .foregroundStyle(Color.ink)
                .tint(.action)
                .preferredColorScheme(.light)
        }
    }
}

struct WelcomeRoot: View {
    @EnvironmentObject private var store: PracticeStore
    @State private var loading = true
    @State private var breath = false

    // Slow simulator launches can finish after the first two screens have passed.
    // Only the screenshot test advances those two screens by tapping.
    private var capturingLaunch: Bool {
        #if DEBUG
        let arguments = ProcessInfo.processInfo.arguments
        return arguments.contains("-headspace-test") && arguments.contains("-headspace-splash")
        #else
        return false
        #endif
    }

    private func finishSplash() {
        breath = !store.journal.onboarded
        loading = false
    }

    @State private var confirmReset = false
    @Environment(\.scenePhase) private var phase

    var body: some View {
        Group {
            if loading {
                Wordmark()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .contentShape(Rectangle())
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("splash")
                    .onTapGesture { if capturingLaunch { finishSplash() } }
                    .task {
                        guard !capturingLaunch else { return }
                        do { try await Task.sleep(for: .seconds(0.65)) } catch { return }
                        finishSplash()
                    }
            } else if breath {
                BreathLaunch()
                    .contentShape(Rectangle())
                    .onTapGesture { if capturingLaunch { breath = false } }
                    .task {
                        guard !capturingLaunch else { return }
                        do { try await Task.sleep(for: .seconds(1.1)) } catch { return }
                        breath = false
                    }
            } else if store.unreadable {
                VStack {
                    EmptyShelf(art: .cloud, title: "Your journal couldn’t open",
                               message: "Restart the app after unlocking your device. You can also clear the unreadable file and start over.")
                    OutlineButton("Clear journal and start over") { confirmReset = true }
                }.padding(24)
                    .confirmationDialog("Permanently clear your journal?", isPresented: $confirmReset, titleVisibility: .visible) {
                        Button("Clear journal", role: .destructive) { store.resetProfile() }
                    }
            } else if store.journal.loggedOut {
                ReturnToProfile()
            } else if store.locked {
                LockedProfile()
            } else if store.journal.welcomeExercise {
                WelcomeBreathing()
            } else if store.journal.guestPreview == true {
                TodayPreview()
            } else if store.journal.onboarded {
                HomeNavigation()
            } else {
                Introduction()
            }
        }
        .background(Color.white.ignoresSafeArea())
        .onChange(of: phase) { _, next in
            if next == .background { store.protectProfile() }
            if next == .active && store.saveIssue { store.persist() }
        }
        .alert("Profile Lock", isPresented: Binding(get: { store.lockNotice != nil },
                                                   set: { if !$0 { store.lockNotice = nil } })) {
            Button("OK") { store.lockNotice = nil }
        } message: { Text(store.lockNotice ?? "") }
        .alert("Couldn’t save your changes", isPresented: $store.saveIssue) {
            Button("Try again") { store.persist() }
            Button("Dismiss", role: .cancel) {}
        } message: { Text("Check that your device has free storage, then try again.") }
    }
}

struct HomeNavigation: View {
    @EnvironmentObject private var store: PracticeStore
    @State private var conversationRefresh = UUID()

    var body: some View {
        VStack(spacing: 0) {
            NavigationStack(path: $store.path) {
                Group {
                    switch store.tab {
                    case .today: TodayView()
                    case .explore: ExploreView()
                    case .profile: ProfileView()
                    case .care: CareView()
                    case .ebb: EbbView().id(conversationRefresh)
                    }
                }
                .toolbar(.hidden, for: .navigationBar)
                .navigationDestination(for: Route.self) { route in
                    screen(route).toolbar(.hidden, for: .navigationBar)
                }
            }
            MiniPlayer(player: store.player)
            if showTabs { BottomTabs(dark: darkBar) }
        }
        .background(Color.white)
        .onChange(of: store.path) { previous, current in
            if case .conversation = previous.last, current.isEmpty { conversationRefresh = UUID() }
        }
        .fullScreenCover(isPresented: $store.showingPlayer) {
            PlayerView(player: store.player).environmentObject(store)
        }
    }

    private var darkBar: Bool {
        guard case .topic(.sleep) = store.path.last else { return false }
        return true
    }

    private var showTabs: Bool {
        switch store.path.last {
        case nil, .topic, .shelf, .history, .reflections: true
        default: false
        }
    }

    @ViewBuilder private func screen(_ route: Route) -> some View {
        switch route {
        case .detail(let practice): DetailView(practice: practice)
        case .course(let course): CourseView(course: course)
        case .shelf(let selection): ShelfView(selection: selection)
        case .topic(let topic): TopicView(topic: topic)
        case .search: SearchView()
        case .settings: SettingsView()
        case .edit: EditProfile()
        case .goals: GoalSettings()
        case .reminders: RemindersView()
        case .history: HistoryView()
        case .reflections: ReflectionsView()
        case .checkIn: CheckInView()
        case .care: CareView()
        case .about: AboutView()
        case .conversation(let id): EbbView(existing: id)
        case .contact: SupportView()
        case .checkInForm(let kind): CheckForm(kind: kind)
        case .account: AccountView()
        case .notifications: NotificationsView()
        case .bedtime: BedtimeReminders()
        case .accessibility: AccessibilitySettings()
        case .device: DevicesView()
        case .offline: ShelfView(selection: .downloads)
        case .pass: GuestPass()
        case .language: LanguageView()
        case .pathway(let pathway): ProgramOverview(path: pathway)
        case .program(let pathway): ProgramSessions(path: pathway)
        case .podcasts: PodcastLibrary()
        case .episodes: EpisodeList()
        case .collection: FeaturedCollection()
        case .careFlow(let destination): CareScreen(destination: destination)
        }
    }
}

struct BottomTabs: View {
    @EnvironmentObject private var store: PracticeStore
    let dark: Bool

    var body: some View {
        HStack(alignment: .top, spacing: 0) {
            ForEach(MainTab.allCases, id: \.self) { tab in
                let active = store.tab == tab
                Button { store.choose(tab) } label: {
                    VStack(spacing: 4) {
                        Image(systemName: tab.symbol).font(.system(size: 21, weight: .semibold))
                            .frame(width: 28, height: 25)
                        Text(tab == .profile && !store.journal.name.isEmpty ? store.journal.name : store.journal.translated(tab.rawValue))
                            .font(.display(12, weight: active ? .bold : .medium))
                            .lineLimit(1).minimumScaleFactor(0.75)
                    }
                    .foregroundStyle((dark ? Color.white : .ink).opacity(active ? 1 : 0.53))
                    .frame(maxWidth: .infinity, minHeight: 51)
                    .background(active ? (dark ? Color.white.opacity(0.12) : .milk) : .clear, in: Capsule())
                    .contentShape(Rectangle())
                }
                .accessibilityIdentifier("tab-" + tab.rawValue)
                .accessibilityAddTraits(active ? .isSelected : [])
                .buttonStyle(.plain)
            }
        }.padding(5)
            .background((dark ? Color.indigoCard : .white).opacity(0.96), in: Capsule())
            .shadow(color: .black.opacity(0.09), radius: 7, y: 2)
            .padding(.horizontal, 17).padding(.vertical, 5)
            .background((dark ? Color.midnight : .white).ignoresSafeArea(edges: .bottom))
    }
}

struct BreathLaunch: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 24, paused: reduceMotion)) { time in
            SkyArt(.launch, phase: reduceMotion ? 0 : sin(time.date.timeIntervalSinceReferenceDate))
                .ignoresSafeArea()
                .overlay(alignment: .top) {
                    Text("Breathe in").font(.display(32)).padding(.top, 31)
                        .accessibilityIdentifier("intro-breathe")
                }
        }
    }
}

struct Introduction: View {
    @EnvironmentObject private var store: PracticeStore
    @State private var step = 0
    @State private var name = ""
    @State private var surname = ""
    @State private var goals: Set<Topic> = []
    @State private var agreed = false
    @State private var signup = false
    @State private var privacy = false
    @State private var asking = false
    @State private var accessIssue = false
    @State private var planAnnual = true
    @State private var demoProfile = false
    @State private var localLabel = ""
    @State private var readyNow = false
    private let choices: [(Topic, String)] = [
        (.sleep, "Sleep soundly"), (.breathe, "Feel calm and relaxed"),
        (.focus, "Reduce distractions"), (.meditate, "Be present and mindful"),
        (.reflect, "Understand my feelings"), (.move, "Move mindfully")
    ]

    var body: some View {
        Group {
            switch step {
            case 0: welcome
            case 1, 2: introductions
            case 3: goalsView
            case 4: welcomePlan
            case 5: planPreview
            default: invite
            }
        }
        .sheet(isPresented: $signup) {
            ProfileSetup(agreed: $agreed) { title, first, last, sample in
                localLabel = title
                name = first
                surname = last
                demoProfile = sample
                signup = false
                step = 1
            }
        }
        .sheet(isPresented: $readyNow) {
            VStack(alignment: .leading, spacing: 13) {
                Text("You’re all set").font(.display(21))
                Text("Your free practice is ready on this device.").font(.display(16, weight: .regular))
                PrimaryButton("OK") { readyNow = false; finish(exercise: false) }
                    .accessibilityIdentifier("free-confirm")
            }.padding(24).presentationDetents([.height(206), .medium])
        }
        .sheet(isPresented: $privacy) {
            VStack(spacing: 20) {
                Text("Your data stays here").font(.display(24))
                Text("OpenHeadspace is an independent app. Your local profile, check-ins, playback activity, and journal are stored on this device. You can clear this data from Settings.")
                    .font(.display(17, weight: .regular)).lineSpacing(5)
                PrimaryButton("Got it") { privacy = false }
            }.padding(24).presentationDetents([.medium, .large])
        }
        .alert("Notifications are off", isPresented: $accessIssue) {
            Button("Continue") { finish(exercise: true) }
        } message: { Text("You can enable them in iPhone Settings and choose a time later.") }
    }

    private var welcome: some View {
        GeometryReader { proxy in
            let height = proxy.size.height + proxy.safeAreaInsets.top + proxy.safeAreaInsets.bottom
            VStack(spacing: 0) {
                SkyArt(.welcome).frame(height: min(height * 0.408, proxy.size.width * 0.91))
                Text("Welcome to OpenHeadspace").font(.display(29)).tracking(-1.0)
                    .lineLimit(1).minimumScaleFactor(0.7).padding(.horizontal, 18).padding(.top, 10)
                    .accessibilityAddTraits(.isHeader)
                Text("A practice for every part of your day").font(.display(17, weight: .regular))
                    .lineLimit(2).minimumScaleFactor(0.8).padding(.horizontal, 18).padding(.top, 8)
                Spacer(minLength: 12)
                VStack(spacing: 11) {
                    HStack(spacing: 9) {
                        Button { agreed.toggle() } label: {
                            Image(systemName: agreed ? "checkmark.square.fill" : "square")
                                .font(.system(size: 17)).frame(width: 30, height: 44)
                                .foregroundStyle(agreed ? Color.action : .ink)
                        }
                        .buttonStyle(.plain).accessibilityIdentifier("intro-consent")
                        .accessibilityLabel("Keep profile data on this device")
                        .accessibilityValue(agreed ? "Yes" : "No")
                        Button { privacy = true } label: {
                            Text("Keep my activity and profile on this device. \(Text("Learn about privacy").underline().foregroundColor(.action))")
                                .font(.display(13, weight: .regular)).lineSpacing(3).multilineTextAlignment(.leading)
                        }.buttonStyle(.plain)
                    }
                    PrimaryButton("Create a local profile") {
                        signup = true
                    }.accessibilityIdentifier("onboarding-start")
                    HStack(spacing: 13) {
                        Rectangle().fill(.black.opacity(0.16)).frame(height: 1)
                        Text("or").font(.display(14, weight: .regular))
                        Rectangle().fill(.black.opacity(0.16)).frame(height: 1)
                    }.padding(.vertical, 3)
                    OutlineButton("Explore first") { finish(exercise: true, preview: true) }
                        .accessibilityIdentifier("onboarding-skip")
                }.padding(.horizontal, 24)
                    .padding(.bottom, proxy.safeAreaInsets.bottom + (height > 760 ? 10 : 4))
            }
            .frame(width: proxy.size.width, height: height)
            .ignoresSafeArea()
        }
    }


    private var introductions: some View {
        VStack(alignment: .leading, spacing: 15) {
            HStack(spacing: 7) {
                ForEach(1...3, id: \.self) { i in
                    Circle().fill(i == step ? Color.ink : .gray.opacity(0.6)).frame(width: i == step ? 11 : 8)
                }
            }.frame(maxWidth: .infinity).padding(.top, 17).padding(.bottom, 28)
            Text(step == 1 ? "A little time\nfor your mind" : "Small moments\nadd up.")
                .font(.display(39)).lineSpacing(1).tracking(-1.2).accessibilityAddTraits(.isHeader)
            Text(step == 1 ? "Try a short exercise, a guided meditation, or an evening story. Find a little space in the middle of everyday life." : "Return to favorite sessions and check in with yourself. See how your practice changes over time.")
                .font(.display(17, weight: .regular)).lineSpacing(4)
            Spacer(minLength: 18)
            ZStack(alignment: .bottom) {
                if step == 1 {
                    HStack(alignment: .bottom, spacing: 16) {
                        Artwork(.orbit).frame(width: 142, height: 142).clipShape(Circle()).offset(y: -12)
                        Artwork(.dream).frame(width: 144, height: 150).clipShape(.rect(cornerRadius: 17)).offset(y: -56)
                    }
                    Artwork(.grove).frame(width: 143, height: 124).clipShape(.rect(cornerRadius: 14)).offset(x: -58, y: 76)
                } else {
                    SkyArt(.blue).frame(height: 180).clipShape(.ellipse).padding(.horizontal, -50)
                    Artwork(.blossom).frame(width: 136, height: 136).clipShape(Circle()).offset(x: -42, y: -55)
                    Artwork(.bubbles).frame(width: 90, height: 90).clipShape(Circle()).offset(x: 78, y: -107)
                }
            }.frame(maxWidth: .infinity)
            PrimaryButton("Continue") { step += 1 }.accessibilityIdentifier("onboarding-next")
        }.padding(24).background(Color.white.ignoresSafeArea())
    }

    private var goalsView: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(spacing: 0) {
                    SkyArt(.blue).frame(height: 207).padding(.top, -60)
                    Text("Which goals would you\nlike to focus on?").font(.display(24)).tracking(-0.5)
                        .multilineTextAlignment(.center).padding(.top, 19)
                    Text("I want to…").font(.display(16, weight: .regular)).foregroundStyle(.secondary)
                        .padding(.top, 9).padding(.bottom, 23)
                    VStack(spacing: 11) {
                        ForEach(choices, id: \.0) { topic, title in
                            ChoiceRow(title: title, selected: goals.contains(topic)) {
                                if goals.contains(topic) { goals.remove(topic) } else { goals.insert(topic) }
                            }.accessibilityIdentifier("goal-" + topic.rawValue)
                        }
                    }.padding(.horizontal, 24).padding(.bottom, 25)
                }
            }.ignoresSafeArea(edges: .top)
            PrimaryButton("Continue") { step = 4 }.accessibilityIdentifier("onboarding-next")
                .padding(.horizontal, 24).padding(.vertical, 12)
        }
    }

    private var welcomePlan: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(spacing: 12) {
                    SkyArt(.blue).frame(height: 207)
                    Text("Let’s get you feeling your best").font(.display(30)).tracking(-0.9)
                        .multilineTextAlignment(.center).padding(.horizontal, 24)
                    Text("Explore activities for your mind").font(.display(17, weight: .regular))
                    VStack(spacing: 10) {
                        ForEach(Topic.allCases.sorted { goals.contains($0) && !goals.contains($1) }) { topic in
                            HStack(spacing: 12) {
                                Text(topic.goal).font(.display(16))
                                Spacer()
                                Artwork(topic.art).frame(width: 70, height: 70).clipShape(Circle())
                            }.padding(13).padding(.leading, 8).background(Color.milk, in: .rect(cornerRadius: 14))
                        }
                    }.padding(.horizontal, 24).padding(.top, 19)
                }
            }.ignoresSafeArea(edges: .top)
            PrimaryButton("Continue") { step = 5 }.accessibilityIdentifier("onboarding-next")
                .padding(.horizontal, 24).padding(.vertical, 12)
        }
    }

    private var planPreview: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(spacing: 15) {
                    SkyArt(.welcome).frame(height: 262)
                    Text("Your free practice").font(.display(26))
                    Text("All sessions are included on this device.").font(.display(16, weight: .regular))
                    Picker("Practice plan", selection: $planAnnual) {
                        Text("Monthly").tag(true)
                        Text("Weekly").tag(false)
                    }.pickerStyle(.segmented).frame(width: 186)
                    VStack(spacing: 26) {
                        planLine("lock.open.fill", "Today", "Choose your first exercise and get to know the library.")
                        planLine("bell.fill", "In a few days", "Return when it suits you or set a reminder.")
                        planLine("sparkles", planAnnual ? "This month" : "This week", "Look back at your activity and reflections.")
                    }.padding(.horizontal, 28).padding(.top, 18)
                }
            }.ignoresSafeArea(edges: .top)
            Text("No charges or automatic renewal").foregroundStyle(.secondary).font(.display(14, weight: .regular))
            PrimaryButton("Continue for free") { step = 6 }.accessibilityIdentifier("onboarding-next")
                .padding(.horizontal, 24).padding(.vertical, 12)
            Button("Go straight to Today") { readyNow = true }.font(.display(15)).frame(minHeight: 44)
                .accessibilityIdentifier("plan-quick")
        }
    }

    private func planLine(_ icon: String, _ label: String, _ caption: String) -> some View {
        HStack(alignment: .top, spacing: 13) {
            Image(systemName: icon).font(.system(size: 16)).foregroundStyle(.white)
                .frame(width: 33, height: 33).background(Color.zest, in: Circle())
            VStack(alignment: .leading, spacing: 6) {
                Text(label).font(.display(18))
                Text(caption).font(.display(16, weight: .regular)).lineSpacing(4)
            }
        }.frame(maxWidth: .infinity, alignment: .leading)
    }

    private var invite: some View {
        VStack(spacing: 18) {
            Spacer(minLength: 18)
            Text("A gentle reminder for your new habit").font(.display(30)).tracking(-0.7)
            Text("Get a daily reminder at 8 AM. You can change the time later.").font(.display(17, weight: .regular)).lineSpacing(4)
            Artwork(.bell).frame(width: 225, height: 225).clipShape(Circle()).padding(.top, 30)
            Spacer()
            PrimaryButton("Remind me") {
                asking = true
                Task {
                    do {
                        let enabled = try await store.schedule(Reminder(enabled: true, hour: 8, minute: 0), night: false)
                        if enabled { finish(exercise: true) } else { accessIssue = true }
                    } catch { accessIssue = true }
                    asking = false
                }
            }.disabled(asking)
            OutlineButton("Maybe later") { finish(exercise: true) }.accessibilityIdentifier("onboarding-later")
        }.multilineTextAlignment(.center).padding(24)
    }

    private func finish(exercise: Bool, preview: Bool = false) {
        var value = store.journal
        value.localLabel = localLabel.isEmpty ? nil : localLabel
        value.guestPreview = preview
        value.monthlyReview = planAnnual
        value.name = String(name.trimmingCharacters(in: .whitespacesAndNewlines).prefix(28))
        value.lastName = String(surname.trimmingCharacters(in: .whitespacesAndNewlines).prefix(28))
        value.exampleAccount = demoProfile
        value.goals = goals
        value.welcomeExercise = exercise
        value.onboarded = true
        store.journal = value
    }
}

struct WelcomeBreathing: View {
    @EnvironmentObject private var store: PracticeStore
    @Environment(\.accessibilityReduceMotion) private var reduced
    @State private var started: Date?
    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 20)) { clock in
            let elapsed = started.map { max(0, clock.date.timeIntervalSince($0)) } ?? 0
            let cycle = max(0, elapsed - 2.8).truncatingRemainder(dividingBy: 8)
            let prompt = cycle < 4 ? "Breathe in" : "Breathe out"
            ZStack {
                if started == nil {
                    LinearGradient(colors: [Color(hex: 0x0752f9), .blue], startPoint: .top, endPoint: .bottom).ignoresSafeArea()
                    VStack(spacing: 13) {
                        Text("Welcome to OpenHeadspace").font(.display(16, weight: .regular))
                        Text("Start with a short exercise to settle in.").font(.display(23)).multilineTextAlignment(.center)
                        Button("Begin") { started = Date() }.buttonStyle(.plain).font(.display(16))
                            .padding(.horizontal, 25).frame(height: 46).background(.white, in: Capsule())
                            .foregroundStyle(Color.ink).accessibilityIdentifier("intro-begin")
                    }.foregroundStyle(.white).padding(24)
                } else {
                    SkyArt(.firstBreaths).ignoresSafeArea()
                    if elapsed < 2.8 {
                        Text("Let’s take three\nbreaths together.").font(.display(25)).foregroundStyle(.white).multilineTextAlignment(.center)
                    } else if elapsed < 26.8 {
                        Circle().stroke(.white.opacity(0.25), lineWidth: 11)
                            .overlay {
                                Circle().trim(from: 0, to: reduced ? 1 : cycle / 8)
                                    .stroke(.white, style: StrokeStyle(lineWidth: 11, lineCap: .round))
                                    .rotationEffect(.degrees(-90))
                            }.padding(.horizontal, 42)
                        VStack(spacing: 9) {
                            Text(prompt).font(.display(32)).accessibilityIdentifier("intro-phase")
                            let count = 3 - Int((elapsed - 2.8) / 8)
                            Text(count == 1 ? "1 breath left" : "\(count) breaths left").font(.display(15))
                        }.foregroundStyle(.white)
                    } else {
                        VStack(spacing: 25) {
                            Text("Remember the blue sky.").font(.display(26)).foregroundStyle(.white)
                                .accessibilityIdentifier("intro-farewell")
                            Artwork(.sunrise).frame(width: 190, height: 190).clipShape(Circle())
                            Button("Done") { finish() }.buttonStyle(.plain).font(.display(16))
                                .frame(width: 126, height: 46).background(.white, in: Capsule())
                        }
                        .task {
                            try? await Task.sleep(for: .seconds(4))
                            if !Task.isCancelled { finish() }
                        }
                    }
                }
            }
            .overlay(alignment: .topTrailing) {
                SymbolButton("xmark", "Skip exercise") { finish() }.padding(17).accessibilityIdentifier("intro-close")
            }
        }
    }

    private func finish() { store.journal.welcomeExercise = false }
}

struct GoalOptions: View {
    @Binding var selection: Set<Topic>
    var body: some View {
        VStack(spacing: 11) {
            ForEach(Topic.allCases) { topic in
                let selected = selection.contains(topic)
                Button {
                    if selected { selection.remove(topic) } else { selection.insert(topic) }
                } label: {
                    HStack(spacing: 15) {
                        Artwork(topic.art).frame(width: 48, height: 48).clipShape(Circle())
                        Text(topic.goal).font(.display(16, weight: .medium)).multilineTextAlignment(.leading)
                        Spacer(minLength: 1)
                        Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                            .font(.system(size: 23)).foregroundStyle(selected ? Color.action : .gray.opacity(0.45))
                    }.padding(9).padding(.trailing, 8)
                        .background(selected ? Color.action.opacity(0.08) : Color.milk, in: .rect(cornerRadius: 18))
                        .overlay { if selected { RoundedRectangle(cornerRadius: 18).stroke(Color.action, lineWidth: 1.5) } }
                        .contentShape(Rectangle())
                }.buttonStyle(.plain)
                    .accessibilityIdentifier("goal-" + topic.rawValue)
                    .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
    }
}

struct MinuteOptions: View {
    @Binding var minutes: Int
    var body: some View {
        VStack(spacing: 12) {
            ForEach([1, 3, 5, 10, 20], id: \.self) { value in
                ChoiceRow(title: value == 1 ? "1 minute" : "\(value) minutes", selected: minutes == value) { minutes = value }
                    .accessibilityIdentifier("length-" + String(value))
            }
        }
    }
}
