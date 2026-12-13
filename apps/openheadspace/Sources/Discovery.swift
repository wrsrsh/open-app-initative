import SwiftUI

struct TodayView: View {
    @EnvironmentObject private var store: PracticeStore
    var preview = false
    private let schedule = Library.list(["perspective", "glass", "reset"])
    @State private var selected: String?
    @State private var hasPlayer = false

    private var active: String? {
        selected ?? schedule.first(where: { !store.journal.completedToday($0.id) })?.id
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                SkyArt(.everyday).frame(height: 105).padding(.horizontal, -24)
                HStack(spacing: 8) {
                    shortcut("clock.fill", "Recents", .recent)
                    shortcut("heart.fill", "Favorites", .favorites)
                }.padding(.top, 4)
                if let point = store.journal.resumePoint, let item = Library.find(point.practiceID), !hasPlayer {
                    Button { store.begin(item, resume: true) } label: {
                        HStack(spacing: 12) {
                            Artwork(item.art).frame(width: 56, height: 48).clipShape(.rect(cornerRadius: 10))
                            VStack(alignment: .leading, spacing: 3) {
                                Text("Jump back in").font(.display(13, weight: .medium)).foregroundStyle(.secondary)
                                Text(item.title).font(.display(16))
                                ProgressView(value: point.position, total: Double(point.duration)).tint(.action)
                            }
                            Image(systemName: "play.circle.fill").font(.system(size: 30)).foregroundStyle(Color.action)
                        }.padding(12).background(Color.milk, in: .rect(cornerRadius: 17))
                    }.buttonStyle(.plain).padding(.top, 17).accessibilityIdentifier("today-resume")
                } else if let course = (Library.courses + Library.programs).first(where: { $0.id == store.journal.activeCourse }) {
                    CourseRow(course: course).padding(.top, 17)
                }
                SectionHeading(store.journal.translated("Your essentials")).padding(.top, 24).padding(.bottom, 16).accessibilityIdentifier("today-greeting")
                VStack(alignment: .leading, spacing: 10) {
                    ForEach(schedule) { item in
                        essential(item, expanded: active == item.id, done: store.journal.completedToday(item.id))
                    }
                }
                .background(alignment: .leading) {
                    Path { path in
                        path.move(to: CGPoint(x: 10, y: active == "perspective" ? 68 : 23))
                        path.addLine(to: CGPoint(x: 10, y: active == "reset" ? 175 : active == nil ? 138 : 218))
                    }.stroke(Color(hex: 0xe5e1db), style: StrokeStyle(lineWidth: 5, lineCap: .round, dash: [5,12]))
                }
                if store.journal.completedToday("perspective") || !store.journal.conversations.isEmpty {
                    HStack(spacing: 7) {
                        Text("Talk things out").font(.display(20))
                        Image(systemName: "sparkles").foregroundStyle(Color.zest).font(.system(size: 18))
                    }.padding(.top, 26).padding(.bottom, 14)
                    HStack(spacing: 12) {
                        ForEach(["Afternoon check-in", "Something’s on my mind"], id: \.self) { title in
                            Button { store.choose(.ebb) } label: {
                                Text(title).font(.display(15, weight: .regular)).multilineTextAlignment(.leading)
                                    .frame(maxWidth: .infinity, minHeight: 48, alignment: .topLeading)
                                    .padding(13).background(Color.milk, in: .rect(cornerRadius: 15))
                            }.buttonStyle(.plain).shadow(color: .black.opacity(0.12), radius: 3, y: 2)
                        }
                    }
                }
                group("What’s helping others", ["anxious", "porch", "thoughts", "break"], action: .shelf(.all))
                let goals = Topic.allCases.filter(store.journal.goals.contains)
                let matched = goals.isEmpty ? Library.list(["walk", "harbor", "tea", "morning"]) : goals.flatMap(Library.items)
                group("Picked with you in mind", matched.map(\.id), action: nil)
                group("Find time to press pause", ["breath", "kindness", "weather", "tea"], action: .topic(.breathe))
                SectionHeading("Learn to meditate").padding(.top, 28)
                CourseRow(course: Library.courses[0]).padding(.top, 14)
                group("Wind down tonight", ["train", "rain", "unwind", "starlight"], action: .topic(.sleep))
            }
            .padding(.horizontal, 24).padding(.bottom, 40)
        }
        .ignoresSafeArea(edges: .top)
        .background(Color.white)
        .onReceive(store.player.$item) { hasPlayer = $0 != nil }
        .onChange(of: store.journal.sessions.first?.id) { _, _ in selected = nil }
        .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged)) { _ in selected = nil }
    }

    private func shortcut(_ image: String, _ title: String, _ shelf: Shelf) -> some View {
        Button { store.open(.shelf(shelf)) } label: {
            HStack(spacing: 5) {
                Image(systemName: image).font(.system(size: 12)).foregroundStyle(Color.ink.opacity(0.7))
                Text(store.journal.translated(title)).font(.display(14))
            }.frame(minHeight: 47).padding(.horizontal, 22).background(Color.milk, in: Capsule())
        }.buttonStyle(.plain).accessibilityIdentifier("today-" + shelf.rawValue.lowercased())
    }

    private func essential(_ item: Practice, expanded: Bool, done: Bool) -> some View {
        let index = schedule.firstIndex(of: item) ?? 0
        let label = ["Try today’s meditation", "Lift your mood", "Take a breath & reset"][index]
        let subtitle = ["Today’s Meditation", "The Wake Up", "Mindful Activity"][index]
        return HStack(spacing: 8) {
            if preview {
                Image(systemName: "lock.fill").font(.system(size: 14)).foregroundStyle(.secondary)
                    .frame(width: 20)
            } else if done {
                Image(systemName: "checkmark.circle.fill").font(.system(size: 20)).foregroundStyle(Color(hex: 0x248548), .white)
                    .frame(width: 20)
            } else {
                Circle().fill(expanded ? Color.zest : .white).frame(width: 18, height: 18)
                    .overlay(Circle().stroke(expanded ? Color(hex: 0xe65f21) : Color(hex: 0xdcd7cf), lineWidth: 2))
                    .frame(width: 20)
            }
            if expanded {
                Button { store.begin(item, minutes: item.minutes[0]) } label: {
                    VStack(alignment: .leading, spacing: 6) {
                        if index == 0 {
                            Label("Daily", systemImage: "sun.max.fill").font(.display(11))
                                .padding(.horizontal, 7).padding(.vertical, 3).background(.white.opacity(0.8), in: Capsule())
                        }
                        Text(item.title).font(.display(17)).lineLimit(2).multilineTextAlignment(.leading)
                        Label(subtitle, systemImage: index == 0 ? "speaker.wave.2.fill" : "play.fill")
                            .font(.display(12, weight: .medium))
                        Text(item.length).font(.display(12, weight: .regular))
                    }
                    .frame(maxWidth: .infinity, minHeight: index == 0 ? 99 : 88, alignment: .leading)
                    .padding(.leading, 16).padding(.trailing, 115).padding(.vertical, 13)
                    .background {
                        if index == 0 {
                            LinearGradient(colors: [Color(hex: 0xffbf1d), Color(hex: 0xffd044)], startPoint: .leading, endPoint: .trailing)
                            GeometryReader { geo in
                                SkyArt(.course).frame(width: geo.size.width * 0.94, height: geo.size.height * 1.6)
                                    .offset(x: geo.size.width * 0.39, y: -geo.size.height * 0.62)
                                    .mask(LinearGradient(colors: [.clear, .black], startPoint: .center, endPoint: .trailing))
                            }
                        } else {
                            ZStack(alignment: .trailing) {
                                let background = index == 1 ? Color.milk : Color.sunshine
                                background
                                Artwork(item.art).frame(width: 171)
                                    .mask(LinearGradient(colors: [.clear, .black], startPoint: .leading, endPoint: .trailing))
                            }
                        }
                    }
                    .clipShape(.rect(cornerRadius: 16))
                    .contentShape(Rectangle())
                }
                .accessibilityIdentifier("today-" + item.id)
                .buttonStyle(.plain)
                .overlay(alignment: .topTrailing) {
                    ItemMenu(item: item).scaleEffect(0.85).background(.white.opacity(0.75), in: Circle())
                        .scaleEffect(0.67).padding(5)
                }
            } else {
                Button { withAnimation(.easeInOut(duration: 0.2)) { selected = item.id } } label: {
                    Text("\(label) · \(item.length)")
                        .font(.display(14, weight: .regular)).foregroundStyle(Color.ink.opacity(0.78))
                        .padding(.leading, 13).padding(.trailing, 8)
                        .frame(maxWidth: .infinity, minHeight: 48, alignment: .leading)
                        .background(done ? Color(hex: 0xe3dfd9) : .milk, in: .rect(cornerRadius: 15))
                        .contentShape(Rectangle())
                }.buttonStyle(.plain).accessibilityIdentifier("expand-" + item.id)
            }
        }
    }

    private func group(_ name: String, _ identifiers: [String], action: Route?) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            if let action {
                Button { store.open(action) } label: {
                    HStack(spacing: 8) {
                        Text(name).font(.display(20)).tracking(-0.4)
                        Image(systemName: "chevron.right").font(.system(size: 11, weight: .semibold))
                            .frame(width: 25, height: 25).background(Color.milk, in: Circle())
                    }
                }.buttonStyle(.plain)
            } else { SectionHeading(name) }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(alignment: .top, spacing: 15) {
                    ForEach(Library.list(identifiers)) { item in
                        Button { store.open(.detail(item)) } label: {
                            VStack(alignment: .leading, spacing: 0) {
                                Artwork(item.art).frame(height: 110)
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(item.title).font(.display(15)).lineLimit(2)
                                    Label(item.kind.rawValue, systemImage: item.kind.symbol).font(.display(12, weight: .regular))
                                    Text(item.length).font(.display(12, weight: .regular))
                                }
                                .frame(maxWidth: .infinity, minHeight: 81, alignment: .topLeading).padding(12)
                            }.frame(width: 164).multilineTextAlignment(.leading)
                                .background(Color.milk).clipShape(.rect(cornerRadius: 16)).contentShape(Rectangle())
                        }.buttonStyle(.plain).accessibilityIdentifier("card-" + item.id)
                    }
                }
            }.contentMargins(.horizontal, 24, for: .scrollContent).padding(.horizontal, -24)
        }.padding(.top, 27)
    }
}

struct ExploreView: View {
    @EnvironmentObject private var store: PracticeStore
    private let columns = [GridItem(.flexible(), spacing: 9), GridItem(.flexible(), spacing: 9)]
    private let topics: [Topic] = [.meditate, .sleep, .move, .focus]
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                Button { store.open(.search) } label: {
                    HStack(spacing: 12) {
                        Image(systemName: "magnifyingglass").font(.system(size: 17, weight: .medium))
                        Text(store.journal.translated("Search Headspace")).foregroundStyle(.secondary).font(.display(16, weight: .regular))
                        Spacer()
                    }.padding(.horizontal, 17).frame(minHeight: 48)
                        .background(Color.milk, in: Capsule()).contentShape(Capsule())
                }.buttonStyle(.plain).accessibilityIdentifier("explore-search")
                LazyVGrid(columns: columns, spacing: 9) {
                    ForEach(topics) { topic in
                        Button { store.open(.topic(topic)) } label: {
                            TopicCard(topic: topic)
                        }.buttonStyle(.plain).accessibilityIdentifier("topic-" + topic.rawValue)
                    }
                }.padding(.top, 15)
                SectionHeading("Featured Collection").padding(.top, 25).padding(.bottom, 14)
                Button { store.open(.collection) } label: {
                    HStack(spacing: 8) {
                        VStack(alignment: .leading, spacing: 7) {
                            Text("Your Mind Matters").font(.display(16))
                            Text("Take a little time to understand how you feel.").font(.display(14, weight: .regular)).lineLimit(2)
                        }.frame(maxWidth: .infinity, alignment: .leading)
                        Staircase().frame(width: 93, height: 115)
                    }.padding(.leading, 22)
                        .background(Color(hex: 0xf69d2e), in: .rect(cornerRadius: 16))
                        .clipShape(.rect(cornerRadius: 16)).multilineTextAlignment(.leading)
                        .foregroundStyle(.white)
                }.buttonStyle(.plain).accessibilityIdentifier("featured-collection")
                VStack(alignment: .leading, spacing: 16) {
                    SectionHeading("Guided Programs")
                    Text("A series of activities and stories to build everyday skills at your own pace.")
                        .font(.display(16, weight: .regular)).lineSpacing(4).padding(.top, -8)
                    ForEach([Library.programs[1], Library.programs[0], Library.programs[2]]) { program in
                        Button { store.open(.pathway(program)) } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 7) {
                                    Text(program.title).font(.display(15))
                                    Label("\(program.sessions.count) sessions", systemImage: "calendar")
                                        .font(.display(12, weight: .regular))
                                }
                                Spacer(minLength: 3)
                                Artwork(program.art).frame(width: 64, height: 64).clipShape(Circle()).offset(y: 11)
                            }.padding(.leading, 15).padding(.trailing, 7).frame(minHeight: 75)
                                .background(programColor(program)).clipShape(.rect(cornerRadius: 13))
                                .foregroundStyle(.white)
                        }.buttonStyle(.plain).accessibilityIdentifier("program-" + program.id)
                    }
                }.padding(.horizontal, 24).padding(.vertical, 25)
                    .background(Color.milk).padding(.horizontal, -24).padding(.top, 24)
                SectionHeading("All Collections").padding(.top, 25).padding(.bottom, 13)
                VStack(spacing: 14) {
                    collection("Podcasts", "Short audio essays on everyday life.", .orbit, .podcasts)
                    collection("New and Popular", "Try something new from the library.", .hill, .shelf(.all))
                    collection("Your Mind Matters", "Explore a collection for your emotional well-being.", .glow, .collection)
                    collection("Learn to meditate", "Start a course and return when you’re ready.", .thought, .shelf(.courses))
                    collection("Breathe", "Pause for a few breaths, anytime.", .breath, .topic(.breathe))
                    collection("Mindful Eating", "Get to know a familiar cup of tea.", .mug, .detail(Library.find("tea")!))
                    collection("The Wake Up", "Start the day with a short animation.", .sunrise, .detail(Library.find("morning")!))
                }
            }.padding(.horizontal, 24).padding(.top, 15).padding(.bottom, 35)
        }
    }

    private func programColor(_ course: Pathway) -> Color {
        switch course.id {
        case "stress": Color(hex: 0x216635)
        case "sleepplan": Color(hex: 0x0939dd)
        default: Color(hex: 0xee577e)
        }
    }

    private func collection(_ name: String, _ caption: String, _ art: SceneArt, _ destination: Route) -> some View {
        Button { store.open(destination) } label: {
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 7) {
                    Text(name).font(.display(16))
                    Text(caption).font(.display(14, weight: .regular)).lineLimit(3).lineSpacing(3)
                }.frame(maxWidth: .infinity, alignment: .leading)
                Artwork(art).frame(width: 98, height: 93).clipShape(Circle()).offset(x: 11, y: 22)
            }.padding(.leading, 22).frame(minHeight: 115)
                .background(Color.milk).clipShape(.rect(cornerRadius: 16)).multilineTextAlignment(.leading)
        }.buttonStyle(.plain).accessibilityIdentifier("collection-" + name)
    }
}

struct Staircase: View {
    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            ForEach(0..<4) { i in
                Rectangle().fill(Color.sunshine.opacity(0.46))
                    .frame(width: CGFloat(i + 1) * 26, height: CGFloat(4 - i) * 19)
            }
            Circle().fill(Color(hex: 0xf56718)).frame(width: 24).offset(x: -75, y: -12)
            Image(systemName: "sparkle").foregroundStyle(.white).offset(x: -67, y: -65)
        }
        .frame(maxHeight: .infinity, alignment: .bottom)
    }
}

struct TopicCard: View {
    let topic: Topic
    private var style: (String, Color) {
        switch topic {
        case .meditate: ("circle.fill", .zest)
        case .sleep: ("moon.stars.fill", Color(hex: 0x9657c6))
        case .focus: ("music.note", .action)
        default: ("forward.fill", Color(hex: 0x39ac55))
        }
    }

    var body: some View {
        HStack(spacing: 11) {
            Image(systemName: style.0).font(.system(size: 22, weight: .bold)).foregroundStyle(style.1)
            Text(topic.rawValue).font(.display(16))
        }
        .frame(maxWidth: .infinity, minHeight: 55)
        .background(Color.milk, in: .rect(cornerRadius: 14))
        .contentShape(Rectangle())
    }
}

struct TopicView: View {
    let topic: Topic
    @EnvironmentObject private var store: PracticeStore
    private var dark: Bool { topic == .sleep }
    private var entries: [Practice] { Library.items(topic) }
    private var hero: Practice { Library.featured(topic) }
    private var extras: [Practice] { entries.filter { $0.id != hero.id } }

    var body: some View {
        Page(topic.rawValue, dark: dark) {
            Text(topic.intro).font(.display(17, weight: .regular)).lineSpacing(4).padding(.top, -12)
            Button { store.open(.detail(hero)) } label: {
                VStack(alignment: .leading, spacing: 8) {
                    Artwork(hero.art).aspectRatio(1.58, contentMode: .fit)
                        .clipShape(.rect(cornerRadius: 15))
                        .overlay(alignment: .topLeading) {
                            Text("Featured").font(.display(13)).foregroundStyle(Color.action).padding(.horizontal, 11).padding(.vertical, 5)
                                .background(.white, in: Capsule()).padding(13)
                        }
                    Text(hero.title).font(.display(20))
                    Label(hero.detail, systemImage: hero.kind.symbol).font(.display(14, weight: .regular))
                        .foregroundStyle(.secondary).padding(.top, -3)
                }.contentShape(Rectangle())
            }.buttonStyle(.plain).accessibilityIdentifier("topic-featured")
            if dark {
                VStack(alignment: .leading, spacing: 15) {
                    SectionHeading("Sleepcasts")
                    Carousel(items: entries.filter { $0.kind == .sleepcast }, dark: true)
                    SectionHeading("Soundscapes").padding(.top, 12)
                    Carousel(items: entries.filter { $0.kind == .soundscape }, dark: true)
                    SectionHeading("Wind downs").padding(.top, 12)
                    ForEach(entries.filter { $0.kind == .windDown }) { ShelfRow(item: $0, dark: true) }
                }
            } else {
                if topic == .meditate || topic == .reflect {
                    SectionHeading("Courses")
                    ForEach(Library.courses.filter { topic == .meditate || $0.id == "feelings" }) { CourseRow(course: $0) }
                }
                if topic == .reflect { OutlineButton("Check in with yourself") { store.open(.checkIn) } }
                SectionHeading("More to explore")
                ForEach(extras) { ShelfRow(item: $0) }
            }
        }
        .environment(\.colorScheme, dark ? .dark : .light)
    }
}

struct ShelfView: View {
    @EnvironmentObject private var store: PracticeStore
    let selection: Shelf
    @State private var filter: Kind?
    @State private var confirmClear = false

    private var ids: [String] {
        switch selection {
        case .favorites: store.journal.favorites
        case .downloads: store.journal.pinned
        case .recent: store.journal.recent
        case .all: Library.entries.map(\.id)
        case .courses: Library.courses.map(\.id)
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            TopBar(title: selection == .downloads ? "Available offline" : selection.rawValue)
            Divider()
            if selection == .favorites || selection == .recent {
                Text(selection == .favorites ? "Find your favorite meditations and exercises here." : "Your recently played sessions appear here.")
                    .font(.display(14, weight: .regular)).foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 22).frame(maxWidth: .infinity, minHeight: 68).background(Color.milk)
            }
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
            if selection == .all {
                FilterBar(filter: $filter)
            } else if selection == .downloads {
                Text("Every session is included on this device. Save your favorites here for quick access offline.")
                    .font(.display(16, weight: .regular)).lineSpacing(4)
            }
            if ids.isEmpty && selection != .favorites && selection != .recent {
                EmptyShelf(art: selection == .favorites ? .blossom : .hill,
                           title: "Nothing here yet",
                           message: selection == .recent ? "Play a session and you’ll find it here." :
                            selection == .favorites ? "Tap the heart on a session or course to find it here." : "Save a session from its detail page.")
                PrimaryButton("Explore") { store.choose(.explore) }
            } else {
                ForEach(ids, id: \.self) { id in
                    if let item = Library.find(id), filter == nil || filter == item.kind {
                        ShelfRow(item: item)
                    } else if let course = Library.courses.first(where: { $0.id == id }) {
                        CourseRow(course: course)
                    }
                }
                if selection == .downloads {
                    OutlineButton("Clear all downloads") { confirmClear = true }
                        .confirmationDialog("Clear all downloads?", isPresented: $confirmClear, titleVisibility: .visible) {
                            Button("Clear downloads", role: .destructive) { store.journal.pinned = [] }
                        }
                }
                if selection == .recent && !ids.isEmpty {
                    OutlineButton("Clear recent sessions") { confirmClear = true }
                        .confirmationDialog("Clear recent sessions?", isPresented: $confirmClear, titleVisibility: .visible) {
                            Button("Clear recent", role: .destructive) { store.journal.recent = [] }
                        } message: { Text("Your activity history will stay the same.") }
                }
            }
                }.padding(.horizontal, 24).padding(.vertical, 15)
            }
        }
    }
}

struct FilterBar: View {
    @Binding var filter: Kind?
    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                chip(nil)
                ForEach(Kind.allCases, id: \.self) { chip($0) }
            }
        }.contentMargins(.horizontal, 24, for: .scrollContent).padding(.horizontal, -24)
    }

    private func chip(_ kind: Kind?) -> some View {
        Button { filter = kind } label: {
            Text(kind?.rawValue ?? "All")
                .font(.display(14, weight: .medium)).padding(.horizontal, 17)
                .frame(minHeight: 40).foregroundStyle(filter == kind ? .white : Color.ink)
                .background(filter == kind ? Color.ink : .milk, in: Capsule())
        }.buttonStyle(.plain).accessibilityAddTraits(filter == kind ? .isSelected : [])
    }
}

private struct SearchArtwork: View {
    var body: some View {
        ZStack {
            Artwork(.forest).frame(width: 59, height: 52).clipShape(.rect(cornerRadius: 9)).offset(x: -49, y: -18)
            Artwork(.dream).frame(width: 69, height: 69).clipShape(Circle()).offset(x: 47, y: -40)
            SkyArt(.firstBreaths).frame(width: 112, height: 112).clipShape(Circle()).offset(x: -6, y: 14)
            Image(systemName: "play.fill").foregroundStyle(Color.zest).font(.system(size: 18))
                .frame(width: 46, height: 46).background(Color.sunshine, in: Circle()).offset(x: 39, y: 50)
        }.accessibilityHidden(true)
    }
}

struct SearchView: View {
    @EnvironmentObject private var store: PracticeStore
    @State private var query = ""
    @State private var filter: Kind?
    @FocusState private var focused: Bool
    private var clean: String { query.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var results: [Practice] {
        Library.entries.filter { item in
            (filter == nil || item.kind == filter) &&
            "\(item.title) \(item.kind.rawValue) \(item.about) \(item.topic.rawValue)".localizedCaseInsensitiveContains(clean)
        }
    }
    private var courses: [Pathway] {
        Library.courses.filter { course in
            filter == nil && "\(course.title) \(course.subtitle) course".localizedCaseInsensitiveContains(clean)
        }
    }
    private var programs: [Pathway] {
        Library.programs.filter { program in
            filter == nil && "\(program.title) \(program.subtitle) program".localizedCaseInsensitiveContains(clean)
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                    BackButton(filled: false)
                    TextField("Search Headspace", text: $query).focused($focused)
                        .font(.display(16, weight: .regular)).submitLabel(.search)
                        .autocorrectionDisabled().textInputAutocapitalization(.never)
                        .accessibilityIdentifier("search-field")
                        .onSubmit { store.journal.rememberSearch(clean); focused = false }
                    if !query.isEmpty {
                        Button { query = ""; filter = nil; focused = true } label: {
                            Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary).frame(width: 28, height: 40)
                        }.buttonStyle(.plain).accessibilityLabel("Clear search")
                    }
            }.padding(.trailing, 13).frame(minHeight: 48)
                .background(Color.paper, in: Capsule())
                .overlay { Capsule().strokeBorder(.black.opacity(0.35), lineWidth: 1.5).allowsHitTesting(false) }
                .padding(.horizontal, 24).padding(.vertical, 12)
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    if clean.isEmpty {
                        if !store.journal.recentQueries.isEmpty {
                            SectionHeading("Recent searches", link: "Clear") { store.journal.recentQueries = [] }
                            ForEach(store.journal.recentQueries, id: \.self) { term in
                                Button { query = term; focused = false } label: {
                                    Label(term, systemImage: "clock").frame(maxWidth: .infinity, alignment: .leading)
                                }.buttonStyle(.plain)
                            }
                        }
                        if store.journal.recentQueries.isEmpty {
                            VStack(spacing: 14) {
                                SearchArtwork().frame(width: 186, height: 156)
                                Text("Explore the library").font(.display(20)).accessibilityAddTraits(.isHeader)
                                Text("Search for meditations, exercises, courses and programs.")
                                    .font(.display(16, weight: .regular)).lineSpacing(5)
                                    .multilineTextAlignment(.center)
                            }.frame(maxWidth: .infinity).padding(.bottom, 16)
                        }
                        if !focused || !store.journal.recentQueries.isEmpty {
                        SectionHeading("Popular searches")
                        ForEach(["Sleep", "Breathe", "Focus", "Meditation", "Rain", "Walk"], id: \.self) { term in
                            Button { query = term; filter = nil; focused = false; store.journal.rememberSearch(term) } label: {
                                HStack {
                                    Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                                    Text(term).font(.display(17, weight: .medium))
                                    Spacer()
                                    Image(systemName: "arrow.up.left").foregroundStyle(.secondary)
                                }.contentShape(Rectangle()).frame(minHeight: 34)
                            }.buttonStyle(.plain)
                        }
                        }
                    } else {
                        FilterBar(filter: $filter)
                        if results.isEmpty && courses.isEmpty && programs.isEmpty {
                            EmptyShelf(art: .thought, title: "No results found", message: "Try another word or choose a different filter.")
                        } else {
                            ForEach(programs) { course in CourseRow(course: course) }
                            ForEach(courses) { CourseRow(course: $0) }
                            ForEach(results) { ShelfRow(item: $0) }
                        }
                    }
                }.frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 24).padding(.vertical, 16)
            }.scrollDismissesKeyboard(.interactively)
        }.onAppear { if query.isEmpty { focused = true } }
            .onDisappear { if !clean.isEmpty { store.journal.rememberSearch(clean) } }
    }
}
