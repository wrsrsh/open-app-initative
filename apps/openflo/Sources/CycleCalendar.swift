import SwiftUI

private let weekdayInitials = ["S","M","T","W","T","F","S"]

struct WeekLabels: View {
    var body: some View {
        HStack(spacing:0) {
            ForEach(0..<7,id:\.self) { i in
                Text(weekdayInitials[i]).font(.system(size:10,weight:.medium)).foregroundStyle(.secondary)
                    .frame(maxWidth:.infinity)
            }
        }.accessibilityHidden(true)
    }
}
struct DateMark: View {
    let date: JournalDay
    let today: JournalDay
    var selected = false
    var recorded = false
    var guess = false
    var logged = false
    var edit = false
    var week = false
    var cycleDay:Int?
    var body: some View {
        let isToday = date == today
        VStack(spacing:3) {
            if week {
                Text(isToday ? "TODAY" : weekdayInitials[date.weekday])
                    .font(.system(size:isToday ? 8.5 : 10, weight:isToday ? .heavy:.medium))
                    .foregroundStyle(isToday ? Color.primary:Color.secondary)
            }
            if edit {
                VStack(spacing:-1) {
                    if isToday {
                        Text("TODAY").font(.system(size:8,weight:.bold)).frame(height:10)
                    } else { Color.clear.frame(height:10) }
                    Text("\(date.day)").font(.system(size:14,weight:.medium))
                        .foregroundStyle(recorded || guess ? Color.rose:Color.primary)
                    ZStack {
                        if recorded {
                            Image(systemName:"checkmark.circle.fill").font(.system(size:22,weight:.bold))
                                .foregroundStyle(.white,Color.rose)
                        } else {
                            Circle().stroke(guess ? Color.rose : Color.secondary,
                                            style:StrokeStyle(lineWidth:1.25,dash:guess ? [2,2]:[])).frame(width:20,height:20)
                        }
                    }.frame(height:22)
                }.opacity(date > today && !guess ? 0.28:1)
            } else {
                ZStack {
                    if selected {
                        Circle().fill(Color.primary.opacity(0.065)).frame(width:week ? 45:41,height:week ? 45:41)
                    }
                    if recorded { Circle().fill(Color.rose).frame(width:32,height:32) }
                    else if guess { Circle().stroke(Color.rose,style:StrokeStyle(lineWidth:1.5,dash:[2.4,3])).frame(width:32,height:32) }
                    Text("\(cycleDay ?? date.day)").font(.system(size:week ? 16:15,weight:selected || isToday ? .bold:.medium))
                        .foregroundStyle(recorded ? Color.white:guess ? Color.rose:Color.primary)
                }.frame(height:week ? 45:41)
                Circle().fill(Color.secondary.opacity(logged ? 0.6:0)).frame(width:4,height:4)
            }
        }
        .frame(maxWidth:.infinity).contentShape(.rect)
        .accessibilityElement(children:.ignore)
        .accessibilityLabel([date.formatted("EEEE, MMMM d, yyyy"), isToday ? "Today":nil,
                             recorded ? "Period":guess ? "Estimate":nil,logged ? "Journal entry":nil]
            .compactMap{$0}.joined(separator:", "))
        .selectedTrait(selected || (edit && recorded))
    }
}
struct MonthGrid: View {
    let month: JournalDay
    let today: JournalDay
    let recorded: Set<Int>
    var active: JournalDay?
    var estimate: CycleHistory?
    var logged = Set<Int>()
    var editing = false
    var hideFuture = false
    var showYear = false
    var dateIdentifier = "date-"
    let choose: (JournalDay) -> Void
    var body: some View {
        let start = month.monthStart
        let rows = (start.weekday+start.lengthOfMonth+6)/7
        VStack(spacing:7) {
            Text(month.formatted(showYear || month.year != today.year ? "MMMM yyyy":"MMMM"))
                .font(.headline).padding(.vertical,6)
            ForEach(0..<rows,id:\.self) { row in
                HStack(spacing:0) {
                    ForEach(0..<7,id:\.self) { column in
                        let offset = row*7+column-start.weekday
                        if offset < 0 || offset >= start.lengthOfMonth {
                            Color.clear.frame(maxWidth:.infinity).frame(height:1)
                        } else {
                            let date = start.advanced(by:offset)
                            Button { choose(date) } label: {
                                DateMark(date:date,today:today,selected:active == date,recorded:recorded.contains(date.ordinal),
                                         guess:estimate?.estimated(date) == true, logged:logged.contains(date.ordinal),edit:editing)
                            }.buttonStyle(.plain).disabled((editing || hideFuture) && date>today)
                                .accessibilityIdentifier(dateIdentifier+date.iso)
                        }
                    }
                }
            }
        }.padding(.horizontal,5)
    }
}

struct PeriodEditor: View {
    @Environment(\.dismiss) var dismiss
    @EnvironmentObject var journal: Journal
    var prefill = true
    @State private var draft = Set<Int>()
    @State private var prepared = false
    @State private var discard = false
    @State private var focus: JournalDay?
    @State private var visibleMonth: Int?
    private var months: [JournalDay] {
        (-60...2).map { journal.today.monthStart.addingMonths($0) }
    }
    var body: some View {
        VStack(spacing:0) {
            WeekLabels().padding(.horizontal,8).padding(.vertical,11)
            Divider()
            Group {
                ScrollView {
                    LazyVStack(spacing:16) {
                        ForEach(months) { month in
                            MonthGrid(month:month,today:journal.today,recorded:draft,active:nil,
                                      estimate:journal.prefs.forecasts ? projected:nil,editing:true,
                                      dateIdentifier:"period-date-",choose:toggle)
                        }
                    }
                    .scrollTargetLayout()
                    .padding(.bottom,50)
                }
                .scrollPosition(id:$visibleMonth,anchor:.top)
                .onAppear {
                    if !prepared {
                        draft = journal.book.periods
                        if prefill && journal.selected <= journal.today { draft.insert(journal.selected.ordinal) }
                        focus = journal.selected
                        let offset = journal.selected.day <= 14 ? -1 : 0
                        let preferred = journal.selected.monthStart.addingMonths(offset)
                        visibleMonth = min(max(preferred,months[0]),months[months.count-1]).id
                        prepared = true
                    }
                }
                .overlay(alignment:.topTrailing) {
                    Button("Today") {
                        withAnimation { visibleMonth = journal.today.monthStart.id }
                    }.font(.footnote.bold()).padding(8).background(.thinMaterial,in:Capsule()).padding(6)
                }
            }
            Divider()
            HStack {
                Button("Cancel") {
                    if draft != journal.book.periods {discard = true} else {dismiss()}
                }.accessibilityIdentifier("period-cancel")
                Spacer()
                Text("\(draft.count) days logged").font(.caption).foregroundStyle(.secondary)
                Spacer()
                Button("Save") {
                    journal.replacePeriodDates(draft)
                    if let focus { journal.selected = focus }
                    dismiss()
                }.fontWeight(.bold).accessibilityIdentifier("period-save")
            }.padding(17)
        }
        .interactiveDismissDisabled(draft != journal.book.periods)
        .confirmationDialog("Discard edits?",isPresented:$discard,titleVisibility:.visible) {
            Button("Discard changes",role:.destructive) { dismiss() }
            Button("Keep editing",role:.cancel) {}
        }
    }
    private var projected: CycleHistory {
        CycleHistory(days:draft, today:journal.today,length:journal.prefs.preferredLength,
                     duration:journal.prefs.preferredDuration,useHistory:journal.prefs.adapt)
    }
    private func toggle(_ day: JournalDay) {
        guard day <= journal.today else { return }
        focus = day
        if !draft.insert(day.id).inserted { draft.remove(day.id) }
    }
}

struct CycleCalendar: View {
    @EnvironmentObject var journal: Journal
    @State private var visibleMonth: Int?
    @State private var visibleYear: Int?
    @State private var yearView = false
    @State private var editing = false
    @State private var logging = false
    @State private var story: StoryTarget?
    @State private var focus: JournalDay?
    @State private var details = true
    @State private var update = 0
    @State private var prior = Set<Int>()
    var body: some View {
        VStack(spacing:0) {
            SheetMonthBar(yearView:$yearView,goToday:{ select(journal.today) })
            if !yearView { WeekLabels().padding(.horizontal,6).padding(.bottom,7) }
            Divider()
            ZStack(alignment:.top) {
                if yearView { yearList }
                else { monthList }
                if update != 0 {
                    VStack(spacing:8) {
                        if update != 3 {ProgressView(value:update == 1 ? 0.16:0.85).tint(.white)}
                        HStack {
                            if update == 3 {Image(systemName:"checkmark").fontWeight(.bold)}
                            Text(update != 3 ? "Updating calendar…" : "Period dates updated").font(.subheadline.weight(.medium))
                        }
                    }.frame(maxWidth:.infinity).padding(15).foregroundStyle(.white)
                        .background(Color(rose:0x087373),in:.rect(cornerRadius:13)).padding(12)
                        .accessibilityElement(children:.combine).accessibilityIdentifier("calendar-update-\(update)")
                }
            }
            if !yearView {
                FloAction("Edit period dates",id:"edit-dates",compact:true) {
                    prior = journal.book.periods
                    editing = true
                }.padding(.vertical,7)
                if details { dayDetails }
            }
        }
        .background(Color.paper)
        .fullScreenCover(isPresented:$editing,onDismiss: {
            if prior != journal.book.periods {
                update = 1
                Task { @MainActor in
                    try? await Task.sleep(for:.milliseconds(1350)); update = 2
                    try? await Task.sleep(for:.milliseconds(1050)); update = 3
                    try? await Task.sleep(for:.seconds(2)); update = 0
                }
            }
            focus = journal.selected
        }) { PeriodEditor(prefill:false) }
        .sheet(isPresented:$logging) { EntryEditor(initialGroup:"") }
        .fullScreenCover(item:$story) { item in StoryViewer(storyID:item.id) }
    }
    private var monthList: some View {
        let history = journal.history
        let entries = Set(journal.book.entries.keys)
        let months = (-60...24).map { journal.today.monthStart.addingMonths($0) }
        return Group {
            ScrollView {
                LazyVStack(spacing:16) {
                    ForEach(months) { month in
                        MonthGrid(month:month,today:journal.today,recorded:journal.book.periods,
                                  active:journal.selected,estimate:journal.prefs.forecasts ? history:nil,logged:entries) { day in
                            journal.selected = day
                            details = true
                        }
                    }
                }.scrollTargetLayout()
            }
            .scrollPosition(id:$visibleMonth,anchor:.top)
            .onAppear {
                visibleMonth = journal.selected.monthStart.id
            }
            .onChange(of:focus) { _,target in
                if let target { withAnimation {visibleMonth = target.monthStart.id} }
                focus = nil
            }
        }
    }
    private var yearList: some View {
        Group {
            ScrollView {
                LazyVStack(spacing:14) {
                    ForEach((journal.today.year-5)...(journal.today.year+2),id:\.self) { year in
                        VStack(spacing:14) {
                        Text(String(year)).floHeading().padding(.top,14)
                        LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:8),count:3),spacing:15) {
                            ForEach(1...12,id:\.self) { m in
                                let date = JournalDay(year,m,1)
                                Button {
                                    select(date == journal.today.monthStart ? journal.today : date)
                                } label: {
                                    MiniMonth(month:date,today:journal.today,periods:journal.book.periods)
                                }
                                .buttonStyle(.plain).accessibilityLabel(date.formatted("MMMM yyyy"))
                                .accessibilityIdentifier("month-"+date.iso)
                            }
                        }.padding(.horizontal,9)
                        }
                    }
                }.scrollTargetLayout()
            }.scrollPosition(id:$visibleYear,anchor:.top)
                .onAppear {visibleYear = journal.selected.year}
        }
    }
    private func select(_ date: JournalDay) {
        journal.selected = date
        focus = date
        yearView = false
        details = true
    }
    private var dayDetails: some View {
        let day = journal.selected
        let entry = journal.selectedEntry
        let number = journal.history.nthDay(day)
        return VStack(alignment:.leading,spacing:12) {
            HStack {
                Text(day.formatted("MMM d") + (number.map { " · Cycle day \($0)" } ?? "")).floHeading(21)
                Spacer()
                Button { details = false } label: { Image(systemName:"xmark.circle.fill").font(.title2).foregroundStyle(.secondary) }
                    .accessibilityLabel("Hide details")
            }
            Text("Symptoms and activities").font(.headline)
            HStack(spacing:9) {
                if let pounds = entry.pounds { Label(String(format:"%.1f",pounds), systemImage:"scalemass").font(.caption) }
                if entry.water>0 {Label("\(entry.water) oz",systemImage:"drop.fill").font(.caption)}
                ForEach(Array(entry.tags.sorted().prefix(4)),id:\.self) { name in
                    Text(TagShelf.icon(name)).font(.title3).accessibilityLabel(name)
                }
                Spacer(minLength:0)
                Button { logging = true } label: { SoftIcon(symbol:"plus",color:.lagoon,size:44,solid:true) }
                    .disabled(day>journal.today).accessibilityLabel("Add entry").accessibilityIdentifier("calendar-entry")
            }.padding(.horizontal,12).padding(.vertical,8).background(Color.quiet,in:Capsule())
            DailyRail(compact:true) { id in
                if id=="log" { logging = true } else { story = StoryTarget(id:id) }
            }
        }.padding(.horizontal,17).padding(.top,14).padding(.bottom,4)
            .background(Color.raisedPaper.shadow(.drop(color:.black.opacity(0.09),radius:9,y:-3)))
    }
}

struct SheetMonthBar: View {
    @Binding var yearView: Bool
    var goToday: () -> Void
    var body: some View {
        HStack {
            CloseFlo()
            Spacer()
            Picker("Calendar view",selection:$yearView) {
                Text("Month").tag(false)
                Text("Year").tag(true)
            }.pickerStyle(.segmented).frame(width:162)
            Spacer()
            Button("Today",action:goToday).font(.subheadline).padding(.trailing,10)
        }.frame(height:50)
    }
}

struct MiniMonth: View {
    let month: JournalDay
    let today: JournalDay
    let periods: Set<Int>
    var body: some View {
        VStack(spacing:3) {
            Text(month.formatted("MMMM")).font(.caption.weight(.bold))
            Canvas { context,size in
                let step = size.width/7
                for day in month.days {
                    let i = day.day-1+month.weekday
                    let point = CGPoint(x:(CGFloat(i%7)+0.5)*step,y:(CGFloat(i/7)+0.5)*step)
                    let logged = periods.contains(day.ordinal)
                    if logged || day == today {
                        let circle = Path(ellipseIn:CGRect(x:point.x-step*0.48,y:point.y-step*0.48,width:step*0.96,height:step*0.96))
                        context.fill(circle,with:.color(logged ? .rose : .quiet))
                    }
                    let mark = Text("\(day.day)").font(.system(size:step*0.55)).foregroundColor(logged ? .white:.primary)
                    context.draw(mark,at:point)
                }
            }.aspectRatio(7.0/6,contentMode:.fit)
        }.contentShape(.rect)
    }
}

struct HistoryScreen: View {
    @EnvironmentObject var journal: Journal
    @Environment(\.dismiss) var dismiss
    @State private var all = false
    var body: some View {
        let history = journal.history
        VStack(alignment:.leading,spacing:0) {
            FlowHeader(title:"Cycle history")
            HStack {
                ForEach([true,false],id:\.self) { choice in
                    Button(choice ? "All":"Last 3 cycles") { all = choice }
                        .font(.subheadline.weight(.medium)).padding(.horizontal,18).padding(.vertical,9)
                        .background(all == choice ? Color.rose:Color.quiet,in:Capsule())
                        .foregroundStyle(all == choice ? Color.white:Color.primary).selectedTrait(all == choice)
                }
            }.padding(.horizontal,18).padding(.bottom,12)
            ScrollView {
                LazyVStack(alignment:.leading,spacing:12) {
                    if history.runs.isEmpty { ContentUnavailableView("No period dates yet",systemImage:"calendar") }
                    else {
                        Text("A cycle starts with the first day of a period. Pink dots are recorded period days.")
                            .font(.footnote).foregroundStyle(.secondary).padding(.horizontal,4)
                        ForEach(Array(history.runs.reversed().prefix(all ? history.runs.count:3))) { run in
                            Button {journal.selected = run.start; dismiss()} label: {
                                JournalCard { CycleStrip(run:run,history:history) }
                            }.buttonStyle(.plain)
                        }
                    }
                }.padding(15)
            }.background(Color.cloud)
        }.background(Color.paper)
    }
}
struct CycleStrip: View {
    let run: PeriodRun
    let history: CycleHistory
    var body: some View {
        let length = history.duration(for:run)
        let current = run == history.runs.last
        VStack(alignment:.leading,spacing:6) {
            HStack {
                VStack(alignment:.leading,spacing:3) {
                    Text((current ? "Current cycle · ":"") + "\(length) \(length == 1 ? "day":"days")").font(.headline)
                    Text(current ? "Started " + run.start.formatted("MMM d") :
                            run.start.formatted("MMM d") + " – " + run.start.advanced(by:length-1).formatted("MMM d"))
                        .foregroundStyle(.secondary).font(.subheadline)
                }
                Spacer()
                Image(systemName:"chevron.right").foregroundStyle(.tertiary).font(.footnote)
            }
            HStack(spacing:3) {
                ForEach(0..<min(length,42),id:\.self) { n in
                    Circle().fill(n < run.count ? Color.rose:Color.quiet).frame(maxWidth:8,maxHeight:8)
                }
                Spacer(minLength:0)
            }.frame(height:10).accessibilityHidden(true)
        }.contentShape(.rect)
    }
}
