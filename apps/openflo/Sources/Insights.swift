import SwiftUI

private struct InsightResult: Identifiable {
    let item: JournalLesson
    let match: ReadingQuery.Match
    let order: Int
    var id: String { item.id }

    static func results(for term: ReadingQuery) -> [InsightResult] {
        guard !term.isEmpty else { return [] }
        var results = [InsightResult]()
        for (index, item) in JournalLesson.all.enumerated() {
            if let match = term.match(title: item.title, summary: item.summary,
                                      topic: item.topic, sections: item.sections) {
                results.append(InsightResult(item: item, match: match, order: index))
            }
        }
        return results.sorted { lhs, rhs in
            if lhs.match.field == rhs.match.field { return lhs.order < rhs.order }
            return lhs.match.field.rawValue < rhs.match.field.rawValue
        }
    }
}

private struct InsightSearchLine: View {
    let result: InsightResult
    var body: some View {
        if let index = result.match.section {
            let section = result.item.sections[index]
            HStack(alignment: .top, spacing: 13) {
                JournalCover(item: result.item)
                    .frame(width: 72, height: 92).clipShape(.rect(cornerRadius: 10))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 6) {
                    Text(result.item.title).font(.subheadline).foregroundStyle(.secondary)
                    Text(section.0).font(.headline)
                    Text(section.1).font(.subheadline).foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").font(.footnote.bold())
                    .foregroundStyle(.secondary).accessibilityHidden(true)
            }
            .multilineTextAlignment(.leading).contentShape(.rect)
            .accessibilityHint("Opens the matching section")
        } else {
            LessonLine(item: result.item)
        }
    }
}

struct InsightsHome: View {
    @EnvironmentObject private var journal:Journal
    @State private var query=""
    @State private var panel:FloPanel?
    @State private var saved=false
    @State private var messages=false
    @State private var selectedResult: InsightResult?
    @FocusState private var searching: Bool
    private func view(_ name:String) { panel = .article(name) }
    var body:some View {
        let term = ReadingQuery(query)
        let results = InsightResult.results(for: term)
        VStack(spacing:0) {
            HStack(spacing:6) {
                Button {panel = .settings} label:{Avatar()}.accessibilityIdentifier("insights-profile")
                InlineSearch(query:$query,id:"insights-search").focused($searching)
                CircleButton("bookmark","Bookmarks",id:"bookmarks"){saved=true}.frame(width:32)
                CircleButton("bell","Notifications",id:"insights-inbox"){messages=true}
                    .overlay(alignment:.topTrailing) {
                        if !journal.prefs.read.contains("rules") {
                            Text("1").font(.system(size:10,weight:.bold)).foregroundStyle(.white)
                                .frame(width:15,height:15).background(Color.rose,in:.circle)
                        }
                    }
            }.padding(.horizontal,14).padding(.vertical,8).background(.thinMaterial)
            ScrollView {
                LazyVStack(alignment:.leading,spacing:26) {
                    if term.isEmpty {
                        if let d=journal.history.nthDay(journal.selected) {
                            VStack(alignment:.leading,spacing:5){
                                Text(journal.prefs.goal == .pregnancy ? "Your pregnancy journal":"Your cycle today").floHeading(24)
                                Text("\(journal.selected.formatted("MMMM d")) · Cycle day \(d)").foregroundStyle(.secondary)
                            }
                        }
                        HStack(alignment:.top) {
                            shortcut("testing","Pregnancy tests")
                            shortcut("cycle","Cycle dates")
                            shortcut("plans","Planning for pregnancy")
                        }
                        rail("Reproductive health 101",["method","cycle","testing","plans"])
                        rail("Your cycle",["irregular","estimate","patterns","visit"])
                        rail("Frequently asked questions",["plans","estimate","irregular","privacy"], context: "questions")
                        rail("A moment to yourself",["rest","sleep","diary"], context: "moments")
                        rail("Popular in OpenFlo",["patterns","privacy","visit","diary"], context: "popular")
                        rail("OpenFlo recommends",["irregular","plans","cycle"], context: "recommended")
                        rail("Keep track of changes",["cycle","testing","patterns","diary"], context: "changes")
                    } else if results.isEmpty {
                        ContentUnavailableView.search(text:query)
                            .accessibilityElement(children: .combine)
                            .accessibilityIdentifier("insights-no-results")
                        Button("Clear search") { query = ""; searching = false }
                            .frame(maxWidth: .infinity, minHeight: 44)
                            .accessibilityIdentifier("insights-clear")
                    } else {
                        Text("Search results").floHeading(24).accessibilityAddTraits(.isHeader)
                        ForEach(results) { result in
                            Button {
                                searching = false
                                selectedResult = result
                            } label: {
                                InsightSearchLine(result: result)
                            }
                            .buttonStyle(.plain)
                            .accessibilityIdentifier("result-" + result.id)
                        }
                    }
                }.padding(.leading,16).padding(.trailing,8).padding(.top,7).padding(.bottom,32)
            }.scrollDismissesKeyboard(.interactively)
                .accessibilityHidden(selectedResult != nil)
        }.background(Color.paper)
            .fullScreenCover(item:$panel){PanelContent(panel:$0)}
            .fullScreenCover(item: $selectedResult) { result in
                NavigationStack {
                    ReadingRoom(articleID: result.id, matchedSection: result.match.section)
                        .toolbar {
                            ToolbarItem(placement: .cancellationAction) { CloseFlo(id: "search-reader-close") }
                        }
                }
            }
            .fullScreenCover(isPresented:$saved){BookmarkLibrary()}
            .fullScreenCover(isPresented:$messages){JournalNotices()}
    }
    private func shortcut(_ id:String,_ name:String) -> some View {
        Button {view(id)} label:{
            VStack(spacing:7) {
                Image(systemName:JournalLesson.get(id).icon).font(.system(size:29,weight:.regular))
                Text(name).font(.system(size:13,weight:.semibold)).minimumScaleFactor(0.8).lineLimit(2).multilineTextAlignment(.center)
            }.frame(maxWidth:.infinity)
        }.buttonStyle(.plain).accessibilityIdentifier("shortcut-"+id)
    }
    private func rail(_ title:String,_ ids:[String], context: String? = nil)->some View {
        VStack(alignment:.leading,spacing:10) {
            Text(title).floHeading(19).accessibilityAddTraits(.isHeader)
            ReadingRail(ids: ids, context: context, show: view)
        }
    }
}

struct LessonLine:View {
    let item:JournalLesson
    var body:some View {
        HStack(alignment:.top,spacing:14) {
            JournalCover(item:item).frame(width:82,height:79).clipShape(.rect(cornerRadius:10))
            VStack(alignment:.leading,spacing:6) {
                Text(item.title).font(.headline)
                Text(item.summary).font(.subheadline).foregroundStyle(.secondary).lineLimit(2)
            }.multilineTextAlignment(.leading)
            Spacer()
        }.contentShape(.rect)
    }
}

struct BookmarkLibrary:View {
    @EnvironmentObject private var journal:Journal
    @State private var panel:FloPanel?
    private var items:[JournalLesson] {JournalLesson.all.filter{journal.prefs.saved.contains($0.id)}}
    private var stories:[JournalStory] {JournalStory.all.filter{journal.prefs.saved.contains("story-"+$0.id)}}
    var body:some View {
        NavigationStack {
            ScrollView {
                VStack(alignment:.leading,spacing:18) {
                    if items.isEmpty && stories.isEmpty {
                        ContentUnavailableView("Nothing saved yet",systemImage:"bookmark",description:Text("Bookmark an insight or a daily story to find it here."))
                            .accessibilityElement(children: .combine)
                            .accessibilityIdentifier("bookmarks-empty")
                    }
                    if !stories.isEmpty {
                        Text("Stories").floHeading(20)
                        ScrollView(.horizontal) {
                            HStack {
                                ForEach(stories){story in
                                    Button {panel = .story(story.id)} label:{
                                        VStack {Image(systemName:story.icon).font(.title);Text(story.title).font(.headline)}
                                            .foregroundStyle(.black).frame(width:107,height:148).padding(5)
                                            .background(story.color,in:.rect(cornerRadius:14))
                                    }.accessibilityIdentifier("saved-story-"+story.id)
                                }
                            }
                        }
                    }
                    if !items.isEmpty {
                        Text("Topics").floHeading(20)
                        ReadingRail(ids:items.map(\.id)){panel = .article($0)}
                    }
                }.frame(maxWidth:.infinity,alignment:.leading).padding()
            }.navigationTitle("Bookmarks")
                .toolbar{ToolbarItem(placement:.cancellationAction){CloseFlo()}}
        }.fullScreenCover(item:$panel){PanelContent(panel:$0)}
    }
}

struct JournalNotices:View {
    @EnvironmentObject var journal:Journal
    var body:some View {
        NavigationStack {
            ScrollView {
                VStack(alignment:.leading,spacing:12) {
                    Text(journal.prefs.read.contains("rules") ? "Earlier":"New").font(.caption.bold()).foregroundStyle(.secondary)
                    NavigationLink {CommunityRules()} label:{
                        HStack(alignment:.top) {
                            SoftIcon(symbol:"pin.fill")
                            VStack(alignment:.leading,spacing:5) {
                                Text("Secret Chats rules").font(.headline)
                                Text("A quick guide to the sample conversations and local profile.").font(.subheadline)
                                Text("Take a look ›").foregroundStyle(Color.rose).bold()
                            }
                            Spacer()
                        }.multilineTextAlignment(.leading).padding(16)
                            .background(Color.rose.opacity(journal.prefs.read.contains("rules") ? 0.04:0.1),in:.rect(cornerRadius:14))
                    }.buttonStyle(.plain).accessibilityIdentifier("notice-rules")
                }.padding(16)
            }.navigationTitle("Notifications").navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement:.cancellationAction){CloseFlo()}
                    ToolbarItem(placement:.primaryAction) {
                        NavigationLink {RemindersScreen()} label:{Image(systemName:"gearshape")}
                            .accessibilityLabel("Notification settings")
                    }
                }
        }
    }
}

struct ReadingRoom:View {
    @EnvironmentObject private var journal:Journal
    let articleID:String
    var matchedSection: Int? = nil
    @AccessibilityFocusState private var focusedSection: Int?
    @State private var measuredMatch: Int?
    @State private var positionedMatch = false
    @State private var focusIndex:Int?
    @State private var compactTitle = false
    private var planning: Bool { articleID == "plans" }
    @State private var query=""
    @State private var related:JournalLesson?
    @State private var playing:JournalEpisode?
    @State private var article=false
    @State private var loading=true
    private var content:JournalLesson {JournalLesson.get(articleID)}
    private var saved:Bool {journal.prefs.saved.contains(articleID)}
    private var course:Bool {articleID=="method"}
    private var topic:Bool {articleID=="plans" || articleID=="irregular"}
    private var available: Bool { JournalLesson.all.contains(where: { $0.id == articleID }) }
    private var matches: [Int] { ReadingQuery(query).matchingSections(in: content.sections) }

    var body: some View {
        ScrollViewReader { reader in
            readingContent.task {
                // Preserve a user's later position when they close a related page,
                // return from a course, or collapse the initial question.
                guard loading else { return }
                if journal.testing && ProcessInfo.processInfo.arguments.contains("-slow-materials") {
                    try? await Task.sleep(for: .seconds(2.3))
                }
                guard !Task.isCancelled else { return }
                loading = false
                guard available else { return }
                journal.book.profile.read.insert("article-" + articleID)
                guard let section = matchedSection, content.sections.indices.contains(section) else { return }
                if topic { focusIndex = section }
            }
            .onChange(of: loading ? nil : measuredMatch) { _, section in
                // Opening an answer adds its content to the scroll view. Only navigate
                // once the marker in that content has a real, laid-out frame.
                guard !positionedMatch, let section, section == matchedSection else { return }
                positionedMatch = true
                reader.scrollTo("reading-match-\(section)", anchor: UnitPoint(x: 0.5, y: 0.18))
                focusedSection = section
            }
        }
    }

    private var readingContent: some View {
        ScrollView {
            VStack(alignment:.leading,spacing:0) {
                if available {
                    hero
                    VStack(alignment:.leading,spacing:21) {
                        if course { syllabus }
                        else if topic {
                            topicContents
                        } else {
                            longRead
                        }
                        if let source=content.source,let url=URL(string:source){
                            Link(destination:url) {
                                Label("Read the NHS source",systemImage:"arrow.up.right.square").font(.subheadline.bold())
                            }
                        }
                        Text("Written for OpenFlo. Educational notes only. Discuss personal medical questions with a healthcare professional.")
                            .font(.caption).foregroundStyle(.secondary)
                        Text("Explore more").floHeading(20)
                        ReadingRail(ids:["diary","cycle","patterns","visit","privacy"].filter{$0 != articleID}) {related=JournalLesson.get($0)}
                    }.padding(.horizontal,17).padding(.bottom,22).padding(.top, planning ? -59 : topic ? 0 : 22)
                } else {ContentUnavailableView("Article unavailable",systemImage:"book.closed")}
            }
        }.scrollDismissesKeyboard(.interactively)
            .overlay {
                if loading {
                    VStack(alignment:.leading,spacing:17){
                        ForEach([0,1,2,3,4,5,6],id:\.self) { index in
                            RoundedRectangle(cornerRadius:11).fill(Color.quiet)
                                .frame(maxWidth:index.isMultiple(of:3) ? 142:.infinity)
                                .frame(height:index==3 || index==5 ? 141:24)
                        }
                        Spacer()
                    }.padding(15).background(Color.paper)
                        .accessibilityElement(children:.ignore).accessibilityLabel("Opening lesson")
                        .accessibilityIdentifier("reading-loading")
                }
            }
            .background(topic ? Color.cloud:Color.paper)
            .onScrollGeometryChange(for: Bool.self) { geometry in
                let offset = geometry.contentOffset.y + geometry.contentInsets.top
                return offset > (planning ? 107 : 185)
            } action: { _, compact in
                compactTitle = compact
            }
            .navigationTitle(topic && !compactTitle ? "" : content.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(topic && !compactTitle ? topicColor : Color.paper, for: .navigationBar)
            .toolbarBackground(topic ? .visible : .automatic, for: .navigationBar)
            .toolbarColorScheme(topic && !compactTitle ? (planning ? .dark : .light) : nil, for: .navigationBar)
            .toolbar {ToolbarItem(placement:.primaryAction){
                if related == nil {
                    Button {
                        if saved {journal.book.profile.saved.remove(articleID)}
                        else {journal.book.profile.saved.insert(articleID)}
                    } label: {
                        Label(saved ? "Remove bookmark" : "Bookmark",
                              systemImage: saved ? "bookmark.fill" : "bookmark")
                            .labelStyle(.iconOnly)
                    }
                    .accessibilityIdentifier("article-save")
                    .accessibilityLabel(saved ? "Remove bookmark" : "Bookmark")
                    .disabled(!available)
                    .id(saved)
                }
            }}
            .sheet(item:$related) { item in PanelContent(panel:.article(item.id)) }
            .fullScreenCover(item:$playing){EpisodePlayer(episode:$0)}
            .navigationDestination(isPresented:$article){
                ScrollView {VStack(alignment:.leading,spacing:20){
                    Text(content.title).floHeading(30)
                    Label("OpenFlo reading guide",systemImage:"book.closed").font(.footnote)
                    JournalCover(item:content).frame(height:212).clipShape(.rect(cornerRadius:13))
                    longRead
                    if let source=content.source,let url=URL(string:source) {Link("NHS source",destination:url)}
                }.padding()}.navigationTitle("Insights")
            }
    }
    @ViewBuilder private var hero:some View {
        if topic {
            VStack(alignment: .leading, spacing: 9) {
                TopicIllustration(planning: planning)
                    .frame(height: planning ? 44 : 107)
                    .padding(.horizontal, -17).accessibilityHidden(true)
                Text(content.title).floHeading(31).accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("reading-hero")
                if planning {
                    Text("Keep your questions, dates and reading in one place.")
                        .font(.callout).lineSpacing(3).fixedSize(horizontal: false, vertical: true)
                    InlineSearch(query:$query, id:"topic-query")
                        .foregroundStyle(Color.primary).background(Color.paper, in: Capsule())
                        .padding(.top, 6)
                }
            }
            .foregroundStyle(planning ? Color.white : .black)
            .padding(.horizontal, 17).padding(.bottom, planning ? 74 : 25)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(topicColor)
        } else {
            VStack(alignment: .leading, spacing: 12) {
                JournalCover(item:content).frame(height:course ? 209:148)
                VStack(alignment:.leading,spacing:10) {
                    Text(content.title).floHeading(32)
                    Text(content.summary).font(.callout).lineSpacing(4)
                }.padding(.horizontal,17).padding(.bottom,20)
            }.foregroundStyle(.black).background(Color(rose:content.palette[0]))
                .accessibilityIdentifier("reading-hero")
        }
    }
    private var topicColor: Color {
        Color(rose: planning ? 0x497d9b : 0xefd5ec)
    }
    @ViewBuilder private var topicContents:some View {
        if planning {
            ScrollView(.horizontal) {
                HStack(alignment: .top, spacing: 10) {
                    ForEach(["cycle","estimate","testing","visit","diary"], id: \.self) { name in
                        let detail = JournalLesson.get(name)
                        Button { related = detail } label: {
                            VStack(alignment: .leading, spacing: 7) {
                                Image(systemName: detail.icon).font(.title2)
                                HStack(spacing: 3) {
                                    Text(detail.title).font(.subheadline.bold())
                                        .fixedSize(horizontal: false, vertical: true)
                                    Spacer(minLength: 1)
                                    Image(systemName: "chevron.right").font(.caption.bold())
                                }
                            }
                            .frame(width: 135, alignment: .leading)
                            .frame(minHeight: 92, alignment: .topLeading).padding(11)
                            .background(Color.raisedPaper, in: .rect(cornerRadius: 12))
                            .multilineTextAlignment(.leading)
                        }.buttonStyle(.plain).accessibilityIdentifier("related-"+name)
                    }
                }
            }.scrollIndicators(.hidden)
        } else {
            VStack(alignment: .leading, spacing: 16) {
                Label("OpenFlo reading guide", systemImage: "books.vertical.fill")
                    .font(.subheadline.bold()).foregroundStyle(Color.rose)
                Text(content.summary).lineSpacing(4)
                Button { article = true } label: { LessonLine(item: content) }
                    .buttonStyle(.plain).accessibilityIdentifier("read-article")
                ForEach(["cycle", "patterns", "visit"], id: \.self) { name in
                    Divider()
                    let detail = JournalLesson.get(name)
                    Button { related = detail } label: { LessonLine(item: detail) }
                        .buttonStyle(.plain).accessibilityIdentifier("related-"+name)
                }
            }.padding(.top, 16)
            InlineSearch(query:$query, id:"topic-query")
        }
        JournalCard {
            Text("Common questions answered").font(.headline)
            if matches.isEmpty { Text("No matching questions.").foregroundStyle(.secondary) }
            ForEach(matches, id: \.self) { i in
                Divider()
                DisclosureGroup(isExpanded: Binding(get: { focusIndex == i }, set: { active in
                    withAnimation { focusIndex = active ? i : nil }
                })) {
                    VStack(alignment: .leading, spacing: 12) {
                        matchIndicator(i)
                        Label("OpenFlo reading guide", systemImage: "book.pages")
                            .font(.footnote.weight(.medium)).foregroundStyle(.secondary)
                        Text(content.sections[i].1).lineSpacing(5)
                            .accessibilityIdentifier("answer-\(i)")
                        if let source = content.source, let url = URL(string: source) {
                            Link("View the NHS reference", destination: url).font(.subheadline.bold())
                        }
                    }.frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.vertical, 10)
                        .accessibilityElement(children: .contain)
                } label: {
                    Text(content.sections[i].0).font(.body.weight(.medium)).padding(.vertical, 7)
                }.tint(.primary).accessibilityIdentifier("question-\(i)")
            }
        }
        .onChange(of: query) { _, _ in
            if let focusIndex, !matches.contains(focusIndex) { self.focusIndex = nil }
        }
        if planning {
            lessonGroup("Understanding your cycle", ["cycle", "estimate", "testing"])
            lessonGroup("Before your visit", ["visit", "privacy", "patterns"])
            lessonGroup("Rest and reflection", ["sleep", "rest", "diary"])
            Button { article = true } label: { LessonLine(item:content) }
                .buttonStyle(.plain).accessibilityIdentifier("read-article")
        }
    }

    private func lessonGroup(_ heading: String, _ lessons: [String]) -> some View {
        VStack(alignment: .leading, spacing: 11) {
            Text(heading).floHeading(20).accessibilityAddTraits(.isHeader)
            ReadingRail(ids: lessons, context: "topic-" + (lessons.first ?? "reading")) {
                related = JournalLesson.get($0)
            }
        }
    }

    @ViewBuilder private func matchIndicator(_ index: Int) -> some View {
        if matchedSection == index {
            Label("Search match", systemImage: "magnifyingglass")
                .font(.caption.bold())
                .padding(.vertical, 5).padding(.horizontal, 9)
                .background(Color.journalBlue.opacity(0.12), in: Capsule())
                .accessibilityFocused($focusedSection, equals: index)
                .accessibilityIdentifier("reading-match-\(index)")
                .id("reading-match-\(index)")
                .onGeometryChange(for: Bool.self) { proxy in
                    proxy.size.width > 0 && proxy.size.height > 0
                } action: { ready in
                    if ready { measuredMatch = index }
                }
        }
    }

    @ViewBuilder private var longRead:some View {
        ForEach(content.sections.indices,id:\.self){i in
            VStack(alignment: .leading, spacing: 7) {
                matchIndicator(i)
                Text(content.sections[i].0).floHeading(21).accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("reading-heading-\(i)")
            }
            Text(content.sections[i].1).lineSpacing(5)
        }
    }
    @ViewBuilder private var syllabus:some View {
        if JournalEpisode.catalog.isEmpty {
            ContentUnavailableView("Course unavailable",systemImage:"film")
            longRead
        } else {
            ForEach(Array(JournalEpisode.catalog.enumerated()),id:\.element.id){i,entry in
                Button {playing=entry} label:{CourseRow(episode:entry,index:i)}
                    .buttonStyle(.plain)
                    .accessibilityLabel(i == 0 ? entry.title : "Episode \(i). \(entry.title)")
                    .accessibilityValue(journal.prefs.lessonBookmark(entry.id, in: entry.timeline).label(in: entry.timeline))
                    .accessibilityHint("Opens a \(entry.seconds)-second video with a transcript")
                    .accessibilityIdentifier("episode-\(i)")
                if i==0 {
                    Button {related=JournalLesson.get("estimate")} label:{
                        MoreRow(title:"Read before you start",icon:"book.fill",color:.rose)
                    }.buttonStyle(.plain)
                }
            }
            longRead
        }
    }
}
