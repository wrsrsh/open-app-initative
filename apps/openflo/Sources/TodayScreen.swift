import SwiftUI

struct TodayScreen: View {
    @EnvironmentObject private var journal: Journal
    @Environment(\.colorScheme) var scheme
    var present: (FloPanel) -> Void
    @State private var scroll: CGFloat = 0
    @State private var nudge = false
    @State private var checkedNote = false
    @State private var stage = 0
    @State private var generation = UUID()
    @State private var weekly = false
    private var history: CycleHistory { journal.history }
    private var day: JournalDay { journal.selected }
    private var isPeriod: Bool { journal.book.periods.contains(day.id) }
    private var until: Int? { history.nextStart.map { day.distance(to:$0) } }
    private var future: Bool { day > journal.today }
    private var mid: Bool { (until ?? 0) > 8 && !isPeriod && journal.prefs.forecasts }
    private var accent: Color { mid ? .lagoon : .rose }
    private var liveTab: Bool { journal.prefs.goal == .pregnancy }
    private var title: String {
        switch day.year == journal.today.year {
        case true: return day.formatted("MMMM d")
        case false: return day.formatted("MMM d, yyyy")
        }
    }
    private var headerTint: Color {
        if scheme == .dark { return mid ? Color(rose:0x05282a) : Color(rose:0x27131e) }
        return mid ? Color(rose:0xedffff) : isPeriod ? Color(rose:0xffecf0) : Color(rose:0xf6ebe5)
    }
    var body: some View {
        ScrollViewReader { proxy in
            VStack(spacing:0) {
                titleBar
                    .background(headerTint.opacity(1-min(1,scroll/130)))
                    .background(.thinMaterial)
                ScrollView {
                    VStack(spacing:0) {
                        top.id("today-top")
                        VStack(spacing:15) {
                            if journal.book.sample && !journal.testing {
                                HStack {
                                    Label("Example journal",systemImage:"leaf.fill").font(.footnote.bold())
                                    Spacer()
                                    Button("Manage") { present(.settings) }.font(.footnote.bold())
                                }.padding(12).background(Color.raisedPaper,in:.rect(cornerRadius:14))
                            }
                            learning
                            if journal.prefs.goals["guide"] != "hide" && !future {questions}
                            stats
                            cycles
                            sleep
                            trends
                            patterns
                            footer
                        }.padding(.horizontal,15).padding(.top,4).padding(.bottom,36)
                    }.floWidth()
                }
                .scrollIndicators(.hidden)
                .onScrollGeometryChange(for:CGFloat.self) { g in
                    max(0,min(150,g.contentOffset.y + g.contentInsets.top))
                } action: { _,value in scroll = value }
                .onChange(of:journal.selected) { _,_ in withAnimation { proxy.scrollTo("today-top",anchor:.top) } }
                .onChange(of:journal.lastLog) { _,value in
                    guard value != nil else { return }
                    withAnimation { proxy.scrollTo("today-top",anchor:.top) }
                    transition()
                }
            }
        }
        .background(Color.cloud)
        .overlay(alignment:.bottom) {
            if nudge {
                Color.black.opacity(0.28).ignoresSafeArea().onTapGesture { nudge = false }
                helperCard.transition(.move(edge:.bottom))
            }
        }
        .animation(.snappy,value:nudge)
        .fullScreenCover(isPresented:$weekly) {WeeklyPreview()}
        .onChange(of:stage) { _,new in
            if new == 0 && !checkedNote && !journal.selectedEntry.tags.isEmpty && journal.selected == journal.today && journal.prefs.goals["guide"] != "hide" {
                checkedNote = true
                nudge = true
            }
        }
    }
    private var titleBar: some View {
        HStack(spacing:6) {
            Button { present(.settings) } label: {
                Avatar().overlay(alignment:.topTrailing) {
                    Circle().fill(Color.rose).frame(width:9,height:9).overlay(Circle().stroke(Color.paper,lineWidth:1.5))
                }.frame(width:47,height:48).contentShape(.rect)
            }
            .buttonStyle(.plain).accessibilityLabel("Profile and settings").accessibilityIdentifier("profile")
            if isPeriod {
                Label("1",systemImage:"bolt.fill").font(.footnote.bold()).foregroundStyle(.orange)
            }
            Spacer()
            CircleButton("calendar","Calendar",id:"calendar"){ present(.calendar) }
        }
        .overlay {
            Button { journal.selected=journal.today } label: {
                VStack(spacing:1) {
                    if !mid { FloWordmark().scaleEffect(0.76).frame(height:18) }
                    Text(title).font(.system(size:16,weight:.medium))
                }
            }.buttonStyle(.plain).accessibilityIdentifier("today-title")
        }
        .padding(.horizontal,8).frame(height:54)
    }
    private var sky: some View {
        let start = headerTint
        let end: Color = {
            if scheme == .dark { return mid ? Color(rose:0x239fa6):Color(rose:0x984158) }
            return mid ? Color(rose:0x7bc7cb):isPeriod ? Color(rose:0xfbdce5) : Color(rose:0xf8f2ed)
        }()
        return ZStack(alignment:.top) {
            if scheme == .dark { Color.black }
            else { LinearGradient(colors:[start,end,Color.cloud],startPoint:.top,endPoint:.bottom) }
            Wave().fill(LinearGradient(colors:[start,end],startPoint:.top,endPoint:.bottom))
                .frame(height:mid ? 355:203)
            if scheme == .light {
                RadialGradient(colors:[.white.opacity(0.58),.clear],center:.topLeading,startRadius:20,endRadius:310)
            }
        }
    }
    private var top: some View {
        VStack(alignment:.leading,spacing:0) {
            week
            if liveTab { pregnancyHero }
            else {
                ZStack {
                    if stage != 0 { saving }
                    else if isPeriod && journal.selectedEntry.energy != nil { energyHero }
                    else { regularHero }
                }
                .frame(maxWidth:.infinity).frame(minHeight:218).animation(.easeInOut(duration:0.32),value:stage)
            }
            if !future {
                if mid && !liveTab {
                    Button { present(.period) } label:{
                        Text("Log period").font(.subheadline.bold()).foregroundStyle(Color(rose:0x007678))
                            .padding(.horizontal,18).frame(height:38).background(Color.white,in:Capsule())
                    }.buttonStyle(.plain).accessibilityIdentifier("period-log")
                        .frame(maxWidth:.infinity).padding(.bottom,28)
                } else { actionRow }
            } else {
                Text("Future days are estimates. Choose today or a past day to record an entry.")
                    .font(.footnote).multilineTextAlignment(.center).frame(maxWidth:.infinity).padding()
            }
            if journal.prefs.goals["stories"] != "hide" {
                DailyRail(compact:false) { id in
                    if id == "log" { present(.logging("")) } else { present(.story(id)) }
                }.padding(.horizontal,15).padding(.top,18).padding(.bottom,12)
            } else if mid && !future {
                FloAction("Log symptoms",id:"rail-log"){present(.logging(""))}.padding(16)
            }
        }
        .background(sky)
    }
    private var week: some View {
        let sunday = day.sunday
        let estimated = history
        return HStack(spacing:0) {
            ForEach(0..<7,id:\.self) { i in
                let d = sunday.advanced(by:i)
                Button { journal.selected = d } label: {
                    DateMark(date:d,today:journal.today,selected:d==day,recorded:journal.book.periods.contains(d.id),
                             guess:!liveTab && journal.prefs.forecasts && estimated.estimated(d),
                             logged:journal.book.entries[d.id] != nil,week:true,
                             cycleDay:journal.prefs.useSequence == true ? estimated.nthDay(d):nil)
                }.buttonStyle(.plain).accessibilityIdentifier("week-"+d.iso)
            }
        }
        .padding(.horizontal,9).padding(.vertical,6)
        .contentShape(.rect)
        .simultaneousGesture(DragGesture(minimumDistance:35).onEnded { gesture in
            let d = gesture.translation
            if abs(d.width) > abs(d.height)*1.5 {
                let target = day.advanced(by:d.width < 0 ? 7:-7)
                if target >= journal.today.addingMonths(-60) && target <= journal.today.addingMonths(24) {journal.selected = target}
            }
        })
    }

    private var regularHero: some View {
        Button { present(.phase) } label: {
            VStack(spacing:12) {
                if isPeriod {
                    Text("Period").font(.headline)
                    Text("Day \(history.bleedingDay(day) ?? 1)").floHeading(40)
                } else if journal.prefs.forecasts, let until, let next = history.nextStart, next >= journal.today && until >= 0 {
                    Text(until == 0 ? "Estimated start" : "Period in").font(.headline)
                    Text(until == 0 ? "Today" : "\(until) \(until == 1 ? "day":"days")").floHeading(41)
                        .accessibilityIdentifier("expected-date")
                } else if let n = history.nthDay(day) {
                    Text("Cycle day").font(.headline)
                    Text("\(n)").floHeading(41)
                } else {
                    Text("Your private calendar").font(.headline)
                    Text(day.formatted("MMM d")).floHeading(39)
                }
                HStack(spacing:6) {
                    Text(detailHint).font(.system(size:15,weight:.medium)).multilineTextAlignment(.center)
                    Image(systemName:"chevron.right").font(.footnote.bold())
                }.padding(.top,12).padding(.horizontal)
            }
            .frame(maxWidth:.infinity).contentShape(.rect)
        }.buttonStyle(.plain).accessibilityIdentifier("cycle-info")
    }
    private var detailHint: String {
        if isPeriod { return "What’s important today? Learn more" }
        if history.runs.isEmpty { return "Add a period date to start your history" }
        if !journal.prefs.forecasts { return "See your recorded cycle dates" }
        if journal.prefs.goal == .planning { return "Review your observations" }
        if let until, until >= 0 && until <= 7 { return "Here’s how your next date is estimated" }
        return "Explore your cycle history"
    }
    private var energyHero: some View {
        VStack(spacing:4) {
            Button {present(.battery(false))} label: {
                HStack(spacing:12) {
                    ChargeGraphic(value:journal.selectedEntry.energy ?? 0,size:79)
                    VStack(alignment:.leading,spacing:6) {
                        Text("How are you feeling?").font(.subheadline.bold())
                        Text("Open your well-being battery").font(.footnote).foregroundStyle(.secondary)
                    }.padding(13).background(Color.raisedPaper,in:.rect(cornerRadius:14))
                }
            }.buttonStyle(.plain).accessibilityIdentifier("battery-open")
            Button { present(.phase) } label: {
                VStack(spacing:5) {
                    Text("Period").font(.headline)
                    Text("Day \(history.bleedingDay(day) ?? 1)").floHeading(28).foregroundStyle(Color.rose)
                    Text("What’s important today? Learn more  ›").font(.subheadline)
                }
            }.buttonStyle(.plain).accessibilityIdentifier("cycle-info")
        }
    }
    private var pregnancyHero: some View {
        let week=journal.prefs.week(on:day)
        return ZStack {
            Circle().fill(RadialGradient(colors:[Color(rose:0xfff0ce),Color(rose:0xf7c9ad),Color(rose:0xf2baa6)],center:.center,startRadius:7,endRadius:139))
                .frame(width:250,height:250)
            VStack(spacing:11) {
                Text(week==1 ? "1 week":"\(week) weeks").floHeading(26).foregroundStyle(Color(rose:0x7a3b2e))
                Bloom(shade:Color(rose:0xe46b40),petals:8).frame(width:62+CGFloat(week)*0.8)
                Button("Details"){weekly=true}.font(.headline).padding(.horizontal,17).padding(.vertical,10)
                    .background(.white,in:.capsule).accessibilityIdentifier("week-details")
            }
        }.frame(maxWidth:.infinity).padding(.vertical,12)
    }
    private var saving: some View {
        VStack(spacing:12) {
            if stage == 1 { ProgressView().tint(.primary).scaleEffect(1.5) }
            else { Image(systemName:"checkmark").font(.system(size:39,weight:.bold)) }
            Text(stage == 1 ? "Updating calendar…" : "Your journal is updated").font(.subheadline.bold())
        }
        .frame(width:205,height:205)
        .background(LinearGradient(colors:stage == 1 ? [.paper,.raisedPaper]:[accent.opacity(0.13),accent.opacity(0.82)],
                                   startPoint:.top,endPoint:.bottom),in:Circle())
        .shadow(color:.black.opacity(0.1),radius:16,y:7)
        .accessibilityElement(children:.combine)
        .accessibilityIdentifier(stage == 1 ? "updating":"updated")
    }
    private func transition() {
        let token = UUID()
        generation = token
        stage = 1
        Task { @MainActor in
            try? await Task.sleep(for:.milliseconds(1400))
            guard generation == token else { return }
            stage = 2
            try? await Task.sleep(for:.milliseconds(1550))
            if generation == token { stage = 0 }
        }
    }
    private var actionRow: some View {
        HStack(spacing:6) {
            if !liveTab { roundAction(isPeriod ? "Edit period":"Log period","drop.fill","period-log",true){ present(.period) } }
            roundAction("Symptoms","plus","symptoms",false) { present(.logging("")) }
            roundAction("Sex","heart","intimacy",false) { present(.logging("Intimacy")) }
            if isPeriod || liveTab { roundAction("Check-in","checkmark.rectangle.stack","checkin",false){present(.checkIn)} }
        }.padding(.horizontal,12).padding(.top,12)
    }
    private func roundAction(_ label:String, _ symbol:String, _ id:String, _ primary:Bool, action:@escaping()->Void) -> some View {
        Button(action:action) {
            VStack(spacing:6) {
                Image(systemName:symbol).font(.system(size:21,weight:.medium))
                    .foregroundStyle(primary ? Color.white:Color.primary)
                    .frame(width:48,height:48).background(primary ? Color.rose:Color.raisedPaper,in:Circle())
                    .shadow(color:.black.opacity(0.1),radius:10,y:7)
                Text(label).font(.system(size:12.5,weight:.medium)).lineLimit(1).minimumScaleFactor(0.73)
            }.frame(maxWidth:.infinity)
        }.buttonStyle(.plain).accessibilityIdentifier(id)
    }
    private var learning: some View {
        JournalCard {
            Text(isPeriod ? "During your period" : mid ? "In your mid-cycle" : "Your pre-period days").font(.headline)
            Button { present(.article("diary")) } label: {
                HStack(alignment:.top) {
                    VStack(alignment:.leading,spacing:15) {
                        Text("Make the most of your journal").floHeading(23)
                        Label("Write down a symptom",systemImage:"pencil")
                        Label("See your last three cycles",systemImage:"calendar")
                        Label("Prepare for a visit",systemImage:"checklist")
                        Text("Start reading").font(.footnote.bold()).foregroundStyle(Color(rose:0x163630))
                            .padding(.horizontal,14).padding(.vertical,9).background(.white,in:Capsule())
                    }.font(.subheadline)
                    Spacer(minLength:0)
                    Bloom(shade:Color(rose:0xffd0b1),petals:7).frame(width:82).rotationEffect(.degrees(16)).padding(.top,30)
                }.padding(17).foregroundStyle(.white).background(Color(rose:0x46645f),in:.rect(cornerRadius:14))
            }.buttonStyle(.plain).accessibilityIdentifier("hero-article")
            Text("Based on your journal").font(.headline)
            ReadingRail(ids:["cycle","sleep","patterns","visit"]) { present(.article($0)) }
        }
    }
    private var questions: some View {
        JournalCard {
            HStack {
                Text("Symptom guide").font(.headline)
                Spacer()
                Button("See all") {present(.article("patterns"))}.foregroundStyle(.secondary)
            }
            VStack(alignment:.leading,spacing:13) {
                Text("What would you like to remember from today?").font(.headline)
                Text("Use your notes, dates and symptoms to prepare questions for your next appointment.")
                MoreRow(title:"My daily check-in",value:"2 cards",icon:"checkmark.square",color:.lagoon)
                FloAction("Check in",id:"lower-checkin") { present(.checkIn) }
            }.padding(17).background(Color(rose:0xffbf52).opacity(0.14),in:.rect(cornerRadius:13))
            Text("Journal prompts cannot diagnose a condition.").font(.caption).foregroundStyle(.secondary)
        }
    }
    private var stats: some View {
        VStack(alignment:.leading,spacing:13) {
            Text("My cycles").floHeading(22)
            JournalCard {
                stat("Previous cycle length",history.lengths.last)
                Divider()
                stat("Previous period length",history.runs.last(where:{$0.last<journal.today})?.count)
                Divider()
                stat("Cycle length variation",history.recentVariation)
                Divider()
                Text("Your journal assistant").font(.headline)
                HStack {
                    SoftIcon(symbol:"bubble.left.and.text.bubble.right.fill")
                    Text("Your personal report is here. Review your entries and the dates you’ve logged.")
                        .padding(12).background(Color.quiet,in:.rect(cornerRadius:12))
                }.font(.subheadline)
                FloAction("See in detail",id:"open-report") { present(.report) }
            }
        }
    }
    private func stat(_ label:String,_ value:Int?) -> some View {
        HStack {
            VStack(alignment:.leading,spacing:5) {
                Text(label).font(.subheadline).foregroundStyle(.secondary)
                Text(value.map{"\($0) \($0 == 1 ? "day":"days")"} ?? "More dates needed").font(.headline)
            }
            Spacer()
            if value != nil {
                Label("RECORDED",systemImage:"checkmark.circle.fill").font(.system(size:10,weight:.bold)).foregroundStyle(Color.lagoon)
            }
        }
    }
    private var cycles: some View {
        let h = history
        return JournalCard {
            Button {present(.history)} label: {
                MoreRow(title:"Cycle history",value:"See all")
            }.buttonStyle(.plain).accessibilityIdentifier("history")
            if h.runs.isEmpty {
                FloAction("Add past dates",compact:true){present(.period)}
            } else {
                ForEach(Array(h.runs.suffix(3).reversed())) { run in
                    Divider()
                    Button {journal.selected=run.start;present(.calendar)} label:{
                        CycleStrip(run:run,history:h)
                    }.buttonStyle(.plain)
                }
            }
        }
    }
    private var sleep: some View {
        JournalCard(color:.night,alignment:.center) {
            HStack(spacing:9) {
                Label("Sleep",systemImage:"moon.stars").font(.caption.bold()).padding(8)
                    .foregroundStyle(Color.night).background(.white,in:Capsule())
                Button("Reports") {present(.graphs)}.font(.caption.bold()).padding(8).background(.white.opacity(0.18),in:Capsule())
                Spacer()
                Image(systemName:"sparkles")
            }
            SleepRing(hours:journal.selectedEntry.sleep,target:journal.prefs.sleepTarget)
            Text("Look back at your sleep entries and see how your nights vary.").multilineTextAlignment(.center).font(.subheadline)
            Button {present(.sleep)} label:{
                Text("Show me").font(.headline).frame(maxWidth:.infinity,minHeight:48).background(.white.opacity(0.13),in:Capsule())
            }.buttonStyle(.plain).accessibilityIdentifier("sleep-report")
        }.foregroundStyle(.white)
    }
    private var trends: some View {
        let history = self.history
        return JournalCard {
            Text("Cycle trends").font(.headline)
            Text(history.lengths.count > 0 ? "Your last \(history.lengths.count) complete cycles are shown below.": "Add periods on two different dates to see the time between them.")
                .font(.subheadline)
            MiniGraph(values:history.lengths.map(Double.init),color:.lagoon,unit:"days").frame(height:210)
            Button("Graphs and reports") {present(.graphs)}.accessibilityIdentifier("open-graphs")
        }
    }
    private var patterns: some View {
        let tag = journal.selectedEntry.tags.sorted().first ?? "Fatigue"
        return JournalCard {
            HStack {
                Text("My symptom patterns").font(.headline)
                Spacer()
                Button("See all"){present(.graphs)}.accessibilityIdentifier("patterns-directory")
            }
            Label(tag,systemImage:"waveform.path.ecg").font(.headline)
            Text("You recorded this on \(journal.book.entries.values.filter{$0.tags.contains(tag)}.count) days in your journal.")
            ForEach(Array(history.runs.reversed().prefix(3))) { run in
                HStack {
                    Text(run.start.formatted("MMM d")).font(.caption).frame(width:54,alignment:.leading)
                    HStack(spacing:4) {
                        ForEach(0..<min(16,history.duration(for:run)),id:\.self) { index in
                            let entry = journal.book.entries[run.start.ordinal+index]
                            Circle().fill(entry?.tags.contains(tag)==true ? Color.rose:Color.quiet).frame(maxWidth:14,maxHeight:14)
                        }
                    }.frame(height:16)
                }
            }
            Button {present(.battery(false))} label:{
                Text("See your observations").font(.subheadline.bold())
                    .frame(maxWidth:.infinity,minHeight:47).background(Color.quiet,in:Capsule())
            }.buttonStyle(.plain).accessibilityIdentifier("view-battery")
        }
    }
    private var footer: some View {
        Text("Dates are estimates based on your entries. Do not use them for contraception. This journal cannot predict ovulation or diagnose a condition.")
            .font(.footnote).foregroundStyle(.secondary).padding(10).multilineTextAlignment(.center)
    }
    private var helperCard: some View {
        JournalCard {
            HStack {
                Text("Journal assistant").font(.subheadline.bold())
                Spacer()
                CircleButton("xmark.circle.fill","Dismiss",id:"skip-assistant"){nudge=false}
            }
            Text("You’ve logged \(journal.selectedEntry.tags.sorted().first?.lowercased() ?? "an entry").")
                .padding(14).background(Color.quiet,in:.rect(cornerRadius:17))
            Text("Would you like to see when it last appeared in your journal?")
                .padding(14).background(Color.quiet,in:.rect(cornerRadius:17))
            FloAction("Let’s start",id:"start-assistant"){ nudge = false; present(.chat("Symptoms")) }
        }.padding(.horizontal,14).padding(.bottom,8)
    }
}
