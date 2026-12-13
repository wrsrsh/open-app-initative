import SwiftUI

struct GoalChange:View {
    @EnvironmentObject var journal:Journal
    @Environment(\.dismiss) private var dismiss
    let goal:JournalGoal
    @State private var index=0
    @State private var week=0
    @State private var saving=false
    @State private var preparing=false
    @State private var progress=0
    @State private var prompt=false
    @State private var prepared=false
    @State private var weekOptions=false
    @State private var answers=[String:String]()
    private var prenatal:Bool {goal == .pregnancy}
    private var questions:[(String,[String])] {
        if prenatal {return [("How often do you feel stressed?",["Rarely","A few times a month","A few times a week","Most days"]),
                             ("What’s your diet like?",["No restrictions","Vegetarian","Vegan","Something else"])]}
        if goal == .planning {return [("How long have you been trying to conceive?",["Just getting started","1 month","2 months","3 months","4 months","5 months","6 months","Longer"]),
                                     ("How would you like to organize your journal?",["Week by week","Month by month","One day at a time"])]}
        return [("What would you like to track?",["Only dates","Dates and symptoms","My daily routine"])]
    }
    private var q:Int {index-(prenatal ? 3:0)}
    private func answerPrompt(_ answer:String?) {
        answers["First pregnancy"]=answer
        progress=100
    }
    private func nextQuestion(){
        if prenatal && q+1==questions.count && !prepared {
            progress=29
            preparing=true
        } else {index+=1}
    }
    private func commit(){
        var p=journal.prefs
        p.goal=goal
        if prenatal {p.pregnancyAnchor=journal.today;p.pregnancyWeek=max(1,week)}
        p.goals.merge(answers,uniquingKeysWith:{_,new in new})
        journal.prefs=p
        journal.selected=journal.today
        dismiss()
        Task{await journal.reschedule()}
    }
    var body:some View {
        VStack(spacing:12) {
            HStack {
                if index>0 {CircleButton("chevron.left","Back",id:"goal-back"){index-=1}}
                else {CloseFlo()}
                ProgressView(value:Double(index+1),total:Double(questions.count+(prenatal ? 4:1))).tint(.primary)
                if q>=0 && q<questions.count {Button("Skip"){nextQuestion()}.accessibilityIdentifier("goal-skip")}
            }.disabled(saving || preparing).opacity(preparing ? 0:1)
            if preparing {
                Spacer()
                ZStack {
                    Circle().stroke(Color.quiet,lineWidth:18)
                    Circle().trim(from:0,to:CGFloat(progress)/100).stroke(Color.rose,style:StrokeStyle(lineWidth:18,lineCap:.round)).rotationEffect(.degrees(-90))
                    Text("\(progress)%").floHeading(42)
                }.frame(width:223,height:223).padding(.bottom,42)
                    .accessibilityElement(children:.combine).accessibilityIdentifier("personal-\(progress)")
                Text("Preparing your personal journal…").floHeading(24).multilineTextAlignment(.center)
                Spacer()
            } else if saving {
                Spacer()
                ProgressView().controlSize(.large)
                Text("Updating your journal…").floHeading(24)
                Spacer()
            } else if prenatal && index==0 {
                Spacer()
                JournalCover(item:JournalLesson.get("plans")).frame(width:244,height:244).clipShape(Circle())
                Text("Your pregnancy journal").floHeading(27)
                Text("Choose a starting week to organize your personal notes. The app won’t calculate a due date or assess development.")
                    .multilineTextAlignment(.center)
                Spacer()
                FloAction("Next",id:"goal-next"){index=1}
            } else if prenatal && index==1 && !weekOptions {
                Spacer()
                ZStack {
                    Circle().fill(LinearGradient(colors:[Color(rose:0xffd7b6),Color(rose:0xfef5ef)],startPoint:.top,endPoint:.bottom))
                    Bloom(shade:Color(rose:0xbe6242),petals:6).frame(width:99,height:99)
                }.frame(width:234,height:234)
                Text("Where would you like to begin?").floHeading(26).multilineTextAlignment(.center)
                Text("Use a starting week you know or choose one to explore the example.").font(.callout).multilineTextAlignment(.center)
                Spacer()
                FloAction("Choose a pregnancy week",id:"pick-week"){weekOptions=true}
            } else if prenatal && index==1 {
                Spacer()
                Text("Select your pregnancy week").floHeading(23)
                Text("Use a week you choose. You can change this later.").foregroundStyle(.secondary).multilineTextAlignment(.center)
                Picker("Pregnancy week",selection:$week) {
                    Text("Select").tag(0)
                    ForEach(1...42,id:\.self){n in Text(String(n)).tag(n)}
                }.pickerStyle(.wheel).accessibilityIdentifier("pregnancy-week")
                Spacer()
                FloAction("Use this week",id:"goal-next",enabled:week>0){index=2}
            } else if prenatal && index==2 {
                Spacer()
                Bloom(shade:.rose).frame(width:175)
                Text("Let’s personalize your journal").floHeading(26).multilineTextAlignment(.center)
                Text("These optional answers stay with your profile.").multilineTextAlignment(.center)
                Spacer()
                FloAction("Personalize",id:"goal-next"){index=3}
                Button("Skip"){index=3+questions.count}
            } else if questions.indices.contains(q) {
                let item=questions[q]
                ScrollView {
                    VStack(spacing:10) {
                        Text(item.0).floHeading(26).multilineTextAlignment(.center).padding(.vertical,24)
                        ForEach(item.1,id:\.self) {option in
                            let chosen=answers[item.0]==option
                            Button {answers[item.0]=option} label:{
                                HStack(spacing:8) {
                                    Text(option).font(.body.weight(.medium))
                                    Spacer()
                                    if chosen {Image(systemName:"checkmark.circle.fill")}
                                }.padding(17).frame(minHeight:63).foregroundStyle(chosen ? Color.white:Color.primary)
                                    .background(chosen ? Color.rose:Color.quiet,in:.rect(cornerRadius:11))
                            }.buttonStyle(.plain).selectedTrait(chosen).accessibilityIdentifier("goal-"+option)
                        }
                    }
                }
                FloAction("Next",id:"goal-next",enabled:answers[item.0] != nil,compact:true){nextQuestion()}
            } else {
                Spacer()
                SoftIcon(symbol:goal.icon,size:99)
                Text(goal.rawValue).floHeading(28)
                if prenatal {Text("Week \(week) · Your selection").font(.headline)}
                VStack(alignment:.leading,spacing:19) {
                    Label("Keep your existing journal",systemImage:"lock.shield.fill")
                    Label("Add and change personal notes",systemImage:"square.and.pencil")
                    Label("Revisit your goals at any time",systemImage:"gearshape")
                }.padding(.vertical)
                Spacer()
                FloAction("Use this goal",id:"confirm-goal"){
                    saving=true
                    Task {
                        try? await Task.sleep(for:.milliseconds(650))
                        if !journal.locked {commit()}
                    }
                }
            }
        }.padding(.horizontal,18).padding(.bottom,14)
            .onAppear{if journal.prefs.pregnancyAnchor != nil {week=journal.prefs.week(on:journal.today)}}
            .task(id:progress) {
                guard preparing else{return}
                do {try await Task.sleep(for:.seconds(journal.testing ? 2:0.85))} catch {return}
                if progress==29 {prompt=true}
                if progress==100 {prepared=true;preparing=false;index+=1}
            }
            .alert("Is this your first pregnancy?",isPresented:$prompt) {
                Button("No"){answerPrompt("No")}
                Button("Yes"){answerPrompt("Yes")}
                Button("Skip",role:.cancel){answerPrompt(nil)}
            } message: {Text("Optional. Your answer stays with the rest of your local preferences.")}
    }
}

struct WeeklyPreview:View {
    @EnvironmentObject private var journal:Journal
    @Environment(\.dismiss) private var dismiss
    @State private var week=1
    @State private var expanded=false
    @State private var writing=false
    @State private var source=false
    private var target:JournalDay {
        let p=journal.prefs
        return (p.pregnancyAnchor ?? journal.today).advanced(by:(week-(p.pregnancyWeek ?? 1))*7)
    }
    var body:some View {
        ZStack(alignment:.bottom) {
            RadialGradient(colors:[Color(rose:0xffefc7),Color(rose:0xe29165),Color(rose:0x793f40)],center:.center,startRadius:62,endRadius:530)
                .ignoresSafeArea()
            VStack(spacing:15) {
                HStack {
                    CloseFlo()
                    Spacer()
                    Text("Pregnancy journal").font(.headline)
                    Spacer()
                    let key="week-\(week)"
                    Button {
                        if journal.prefs.saved.contains(key) {journal.book.profile.saved.remove(key)}
                        else {journal.book.profile.saved.insert(key)}
                    } label:{Image(systemName:journal.prefs.saved.contains(key) ? "bookmark.fill":"bookmark").frame(width:44,height:44)}
                        .accessibilityLabel("Bookmark week")
                }.foregroundStyle(.white)
                Spacer()
                if !expanded {
                    Bloom(shade:Color(rose:0xcd5a39),petals:5+(week/7)).frame(width:93+CGFloat(week)*3.7)
                        .rotationEffect(.degrees(Double(week)*4.6))
                        .shadow(color:.brown.opacity(0.41),radius:19,x:6,y:12)
                        .accessibilityHidden(true)
                    Spacer()
                }
                ScrollViewReader {proxy in
                    ScrollView(.horizontal) {
                        HStack(spacing:9) {
                            ForEach(1...42,id:\.self){n in
                                Button {withAnimation{week=n}} label:{
                                    Text("Week \(n)").font(.subheadline.bold()).padding(.horizontal,17).padding(.vertical,10)
                                        .foregroundStyle(week==n ? Color.black:Color.white)
                                        .background(.white.opacity(week==n ? 1:0.2),in:Capsule())
                                }.buttonStyle(.plain).selectedTrait(week==n).id(n).accessibilityIdentifier("weekly-\(n)")
                            }
                        }.padding(.horizontal,12)
                    }.scrollIndicators(.hidden).accessibilityIdentifier("week-strip")
                        .onChange(of:week,initial:true){_,new in proxy.scrollTo(new,anchor:.center)}
                }
                VStack(alignment:.leading,spacing:15) {
                    Button {withAnimation{expanded.toggle()}} label:{
                        VStack {
                            Capsule().fill(Color.secondary.opacity(0.34)).frame(width:41,height:5).padding(.bottom,7)
                            HStack {
                                Text("Your week \(week)").floHeading(25)
                                Spacer()
                                Image(systemName:expanded ? "chevron.down":"chevron.up")
                            }
                        }.contentShape(.rect)
                    }.buttonStyle(.plain).accessibilityIdentifier("week-more")
                    Text("Starting \(target.formatted("MMMM d, yyyy")) · Based on your selected week").font(.subheadline).foregroundStyle(.secondary)
                    if expanded {
                        ScrollView {
                            VStack(alignment:.leading,spacing:19) {
                                Text("A moment for you").floHeading(21)
                                Text(["Is there anything you want to ask at your next visit?","What support would you like this week?","What is one thing you’d like to remember?"][(week-1)%3])
                                Label("Week \(week) is a journal label. The illustration is decorative.",systemImage:"info.circle")
                                    .font(.subheadline)
                                let days=(0..<7).map{target.advanced(by:$0)}
                                ForEach(days) {day in
                                    HStack {
                                        Text(day.formatted("EEEE, MMM d"))
                                        Spacer()
                                        if !journal.book.answer(day).isEmpty {Image(systemName:"checkmark.circle.fill").foregroundStyle(Color.lagoon)}
                                    }
                                    Divider()
                                }
                                DisclosureGroup("References",isExpanded:$source) {
                                    Link("NHS week-by-week guide to pregnancy",destination:URL(string:JournalSources.pregnancy)!).padding(.vertical)
                                }
                            }
                        }
                    }
                    if target<=journal.today {
                        FloAction("Add a note",id:"weekly-note"){
                            journal.selected=min(target.advanced(by:6),journal.today);writing=true
                        }
                    }
                }.padding(20).background(Color.paper,in:.rect(topLeadingRadius:19,topTrailingRadius:19))
            }
        }.onAppear{week=journal.prefs.week(on:journal.selected)}
            .sheet(isPresented:$writing){EntryEditor(initialGroup:"Notes")}
    }
}

struct ChartDirectory:View {
    @EnvironmentObject private var journal:Journal
    @State private var panel:FloPanel?
    @State private var chart:StoryTarget?
    var body:some View {
        List {
            Section {
                NavigationLink("Cycle length"){LengthBreakdown(periods:false)}.accessibilityIdentifier("cycle-length")
                NavigationLink("Period length & intensity"){LengthBreakdown(periods:true)}.accessibilityIdentifier("period-length")
                NavigationLink("Patterns of your body"){TagPatterns()}.accessibilityIdentifier("symptom-patterns")
                ForEach(["Weight","Temperature","Sleep","Steps","Water","Energy"],id:\.self){name in
                    Button {chart=StoryTarget(id:name)} label:{MoreRow(title:name,icon:"chart.xyaxis.line",color:.lagoon)}.buttonStyle(.plain)
                        .accessibilityIdentifier("graph-"+name)
                }
            } header:{ Text("What would you like to analyze?").textCase(nil).font(.headline) }
            Button("Report for a visit"){panel = .report}.frame(maxWidth:.infinity).accessibilityIdentifier("chart-report")
        }.navigationTitle("Graphs & reports").navigationBarTitleDisplayMode(.inline)
            .fullScreenCover(item:$panel){PanelContent(panel:$0)}
            .fullScreenCover(item:$chart){GraphsScreen(initial:$0.id)}
    }
}

struct LengthBreakdown:View {
    @EnvironmentObject var journal:Journal
    var periods:Bool
    @State private var editing=false
    var body:some View {
        let history=journal.history
        let values=periods ? history.runs.map(\.count):history.lengths
        let longest=values.max() ?? 1
        ScrollView {
            VStack(alignment:.leading,spacing:22) {
                if !values.isEmpty {
                    let mean=Double(values.reduce(0,+))/Double(values.count)
                    Text("Average \(periods ? "period":"cycle") length · \(mean.formatted(.number.precision(.fractionLength(0...1)))) days")
                        .font(.headline).padding(.bottom,20)
                }
                ForEach(history.runs.reversed()) {run in
                    let n=periods ? run.count:history.duration(for:run)
                    VStack(alignment:.leading,spacing:8) {
                        Text(run.start.formatted("MMM d, yyyy")+(run==history.runs.last && !periods ? " · Current cycle":"")).font(.subheadline)
                        HStack {
                            GeometryReader {box in
                                Capsule().fill(Color.quiet)
                                Capsule().fill(Color.rose.gradient).frame(width:box.size.width*Double(n)/Double(max(n,longest)))
                            }.frame(height:18)
                            Text("\(n) days").font(.subheadline.bold()).foregroundStyle(run==history.runs.last ? Color.rose:Color.primary)
                        }
                        if periods {
                            let tags=(0..<run.count).compactMap {i in
                                journal.book.answer(run.start.advanced(by:i)).tags.intersection(["Light","Medium","Heavy"]).first
                            }
                            if !tags.isEmpty {Text(tags.joined(separator:" · ")).font(.footnote).foregroundStyle(.secondary)}
                        }
                    }
                }
                Button("Add previous periods"){editing=true}.frame(maxWidth:.infinity).accessibilityIdentifier("length-add")
            }.padding(18)
        }.navigationTitle(periods ? "Period length & intensity":"Cycle length").navigationBarTitleDisplayMode(.inline)
            .fullScreenCover(isPresented:$editing){PeriodEditor()}
    }
}

struct TagPatterns:View {
    @EnvironmentObject var journal:Journal
    @State private var selected:String?
    @State private var expanded=false
    private var tags:[String] {Array(Set(journal.book.entries.values.flatMap(\.tags))).sorted()}
    var body:some View {
        let tag=selected ?? tags.first ?? ""
        let history=journal.history
        ScrollView {
            if tags.isEmpty {ContentUnavailableView("No tags yet",systemImage:"calendar")}
            else {
                VStack(alignment:.leading,spacing:18) {
                    Picker("Show dates for",selection:Binding(get:{tag},set:{selected=$0})){
                        ForEach(tags,id:\.self){item in Text(item).tag(item)}
                    }
                    Text("When you logged \(tag.lowercased())").floHeading(24)
                    let limit=expanded ? history.runs.count:1
                    ForEach(Array(history.runs.reversed().prefix(limit))) {run in
                        let size=history.duration(for:run)
                        let days=(0..<min(size,365)).filter{journal.book.answer(run.start.advanced(by:$0)).tags.contains(tag)}
                        JournalCard {
                            Text(run.start.formatted("MMM d, yyyy")).font(.subheadline)
                            HStack(spacing:3){
                                ForEach(0..<min(size,42),id:\.self) {i in
                                    Circle().fill(days.contains(i) ? Color.lavender:Color.quiet).frame(maxWidth:11,maxHeight:11)
                                }
                            }
                            Text(days.isEmpty ? "No entries":"Days "+days.map{String($0+1)}.joined(separator:", ")).font(.footnote)
                        }
                    }
                    if history.runs.isEmpty {Text("Add your period dates to compare entries across cycles.")}
                    if !expanded && history.runs.count>1 {
                        Button("See all cycles"){expanded=true}.accessibilityIdentifier("pattern-all")
                    }
                    Text("Entries show what you logged. They cannot establish a cause.").font(.footnote).foregroundStyle(.secondary)
                }.padding(16)
            }
        }.navigationTitle("Patterns of your body").navigationBarTitleDisplayMode(.inline).background(Color.cloud)
    }
}
