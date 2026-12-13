import SwiftUI

struct SleepRing:View {
    let hours:Double?
    let target:Double?
    var size:CGFloat=181
    private var progress:Double { min(1,max(0,(hours ?? 0)/max(0.25,target ?? 24))) }
    var body:some View {
        ZStack {
            Circle().stroke(.primary.opacity(0.17),lineWidth:10)
            Circle().trim(from:0,to:progress).stroke(.primary,style:StrokeStyle(lineWidth:10,lineCap:.round))
                .rotationEffect(.degrees(-90))
            if let target,let hours,hours>=target {
                Image(systemName:"checkmark.circle.fill").font(.title2).foregroundStyle(.green,.white)
                    .offset(x:-size*0.34,y:-size*0.36)
            }
            VStack(spacing:4) {
                if let hours {
                    Text(hoursMinutes(hours)).floHeading(26)
                    Text("Time asleep").font(.subheadline).opacity(0.75)
                } else {
                    Image(systemName:"moon.stars.fill").font(.title)
                    Text("No entry").font(.subheadline)
                }
            }
        }.frame(width:size,height:size).padding(.vertical,16).accessibilityElement(children:.combine)
    }
}

struct SleepScreen:View {
    @EnvironmentObject private var journal:Journal
    @Environment(\.dismiss) private var dismiss
    @State private var selected=0
    @State private var edit=false
    @State private var showGraph=false
    @State private var article=false
    private var hours:Double? {journal.selectedEntry.sleep}
    private var target:Double? {journal.prefs.sleepTarget}
    var body: some View {
        VStack(spacing:16) {
            VStack(spacing:10) {
                HStack(spacing:5) {
                    ForEach(0..<2,id:\.self) {n in
                        Capsule().fill(.white.opacity(n<=selected ? 1:0.25)).frame(height:2.5)
                    }
                }
                HStack {
                    Text("\(journal.selected.formatted("MMMM d")) · Daily sleep report").font(.subheadline)
                    Spacer()
                    CloseFlo()
                }
                TabView(selection:$selected) {
                    ScrollView {
                        VStack(spacing:17) {
                            SleepRing(hours:hours,target:target,size:190)
                            Text("Rise and shine").floHeading(25)
                            Text("How do you feel after last night? Add a note for your future self.").font(.callout)
                                .multilineTextAlignment(.center).padding(.horizontal,22)
                            HStack {
                                detail("Time asleep",hours,"moon.fill")
                                Divider().frame(height:48).overlay(Color.white.opacity(0.3))
                                detail("Your target",target,"flag.fill")
                            }.padding(.vertical,14).background(.white.opacity(0.11),in:.rect(cornerRadius:12))
                            Button(hours==nil ? "Log sleep":"Edit sleep") {edit=true}.font(.headline)
                                .padding(12).background(.white.opacity(0.1),in:Capsule()).accessibilityIdentifier("sleep-edit")
                                .disabled(journal.selected>journal.today)
                            Text("Based only on your journal entries.").font(.caption).opacity(0.7)
                        }.padding(.top,16)
                    }.tag(0)
                    ScrollView {
                        VStack(spacing:19) {
                            ZStack {
                                Circle().fill(Color.lavender.opacity(0.18))
                                Image(systemName:"bed.double.fill").font(.system(size:82)).foregroundStyle(.white,.purple)
                                Image(systemName:"moon.stars.fill").font(.system(size:58)).foregroundStyle(Color.lavender,.yellow)
                                    .offset(x:46,y:-79)
                            }.frame(width:236,height:236)
                            Text("A week of nights").floHeading(26)
                            let values=(0..<7).reversed().compactMap{journal.book.answer(journal.selected.advanced(by:-$0)).sleep}
                            if !values.isEmpty {
                                let mean=values.reduce(0,+)/Double(values.count)
                                Text("You logged \(values.count) \(values.count==1 ? "night":"nights") in the last week, averaging \(hoursMinutes(mean)). Blank days are excluded.")
                                    .multilineTextAlignment(.center).lineSpacing(4).padding(.horizontal,22)
                            } else {Text("Add a sleep time to start your history.")}
                            Button("See the chart") {showGraph=true}.padding().background(.white.opacity(0.15),in:Capsule())
                        }
                    }.tag(1)
                }.tabViewStyle(.page(indexDisplayMode:.never))
            }.padding(.horizontal,16).padding(.top,16)
                .background {
                    ZStack {
                        LinearGradient(colors:[Color(rose:0x472f74),.night],startPoint:.topLeading,endPoint:.bottom)
                        Stars()
                    }
                }.clipShape(.rect(cornerRadius:18))
            HStack {
                CircleButton("chevron.left","Previous page",id:"sleep-back"){selected=0}.disabled(selected==0)
                Spacer()
                Button {article=true} label:{
                    Label("About sleep reports",systemImage:"chevron.up").font(.footnote.bold())
                        .padding(12).background(.white.opacity(0.14),in:Capsule())
                }
                Spacer()
                CircleButton(selected==0 ? "chevron.right":"checkmark","Next page",id:"sleep-next"){
                    if selected==0 {selected=1} else {dismiss()}
                }
            }
        }.foregroundStyle(.white).background(Color.black.ignoresSafeArea())
            .sheet(isPresented:$edit) {RestEditor(initial:journal.selectedEntry){journal.setEntry($0,on:journal.selected)}}
            .fullScreenCover(isPresented:$article){PanelContent(panel:.article("sleep"))}
            .fullScreenCover(isPresented:$showGraph){GraphsScreen(initial:"Sleep")}
    }
    func detail(_ label:String,_ value:Double?,_ symbol:String) -> some View {
        VStack(spacing:5) {
            Image(systemName:symbol)
            Text(label).font(.caption)
            Text(value.map(hoursMinutes) ?? "—").font(.headline)
        }.frame(maxWidth:.infinity)
    }
}

struct Stars:View {
    var body:some View {
        GeometryReader { box in
            ForEach(0..<17,id:\.self) {n in
                Image(systemName:n%3==0 ? "sparkle":"circle.fill")
                    .font(.system(size:n%3==0 ? 10:3)).foregroundStyle(.white.opacity(0.31))
                    .position(x:box.size.width*CGFloat((n*97+41)%113)/113,y:box.size.height*CGFloat((n*31+54)%97)/97)
            }
        }.accessibilityHidden(true).allowsHitTesting(false)
    }
}

struct BatteryScreen:View {
    @EnvironmentObject private var journal: Journal
    @State private var chat: Bool
    @State private var score: Double=50
    @State private var chart:Int?
    @State private var action:FloPanel?
    @State private var edit=false
    @State private var explanation=false
    init(chatFirst:Bool){_chat=State(initialValue:chatFirst)}
    private var entry:DayEntry {journal.selectedEntry}
    private var today:JournalDay {journal.selected}
    private var points:[JournalSeriesPoint] {
        (-6...0).map {i in
            let d=today.advanced(by:i)
            return JournalSeriesPoint(id:i+6,label:i==0 ? "Today":String(d.day),value:journal.book.answer(d).energy.map(Double.init))
        }
    }
    var body:some View {
        VStack(spacing:0) {
            HStack {CloseFlo();Spacer()}
                .overlay {
                    Picker("View",selection:$chat) {
                        Text("Chat").tag(true)
                        Text("Battery").tag(false)
                    }.pickerStyle(.segmented).frame(width:164).accessibilityIdentifier("battery-tabs")
                }
            if chat { ConversationThread(topic:"Energy",battery:true) }
            else {
                ScrollView {
                    VStack(spacing:16) {
                        ZStack {
                            Image(systemName:"cloud.fill").font(.system(size:55)).foregroundStyle(.white.opacity(0.8)).offset(x:-113,y:-24)
                            Image(systemName:"cloud.fill").font(.system(size:43)).foregroundStyle(.white.opacity(0.8)).offset(x:113,y:21)
                            ChargeGraphic(value:entry.energy ?? 0,size:97)
                        }.padding(.top,12)
                        if points.contains(where:{$0.value != nil}) {
                            SeriesPlot(points:points,unit:"%",color:Color(rose:0xff8a40),highlighted:$chart)
                                .frame(height:164).padding(.horizontal,-10)
                        }
                        if let day=journal.history.nthDay(today) {
                            Text("Cycle day \(day)" + (journal.book.periods.contains(today.ordinal) ? " · Period":"")).font(.caption)
                        }
                        Text(entry.energy == nil ? "How much energy do you have?":"Your energy today").floHeading(24)
                            .multilineTextAlignment(.center)
                        Button(entry.energy == nil ? "Record your energy":"Edit your energy") {
                            score=Double(entry.energy ?? 50)
                            edit=true
                        }.disabled(today>journal.today).font(.subheadline.bold()).accessibilityIdentifier("battery-edit")
                        Button {action = .logging("Symptoms")} label:{
                            JournalCard {
                                Label("Today’s symptoms",systemImage:"list.bullet").font(.subheadline)
                                Text(entry.tags.sorted().map{TagShelf.icon($0)}.joined(separator:" ")).font(.title)
                                if entry.tags.isEmpty {Text("Add symptoms").font(.headline)}
                            }
                        }.buttonStyle(.plain).disabled(today>journal.today).accessibilityIdentifier("battery-symptoms")
                        Button { action = .sleep } label:{
                            JournalCard {
                                Label("Sleep",systemImage:"moon.stars").font(.subheadline)
                                Text(entry.sleep.map(hoursMinutes) ?? "No entry").floHeading()
                                Text("Time asleep").font(.caption).foregroundStyle(.secondary)
                            }
                        }.buttonStyle(.plain)
                        JournalCard {
                            Label("Activity level",systemImage:"figure.walk").font(.subheadline)
                            Text(entry.steps.map{"\($0) steps"} ?? "No entry").floHeading()
                            let sports = TagShelf.find("Activity")?.tags ?? []
                            Text(entry.tags.intersection(sports).sorted().joined(separator:" · ")).font(.caption)
                        }
                        Button("Learn how your battery works"){explanation=true}.font(.footnote)
                    }.padding(16)
                }
            }
        }
        .background(LinearGradient(colors:[Color.rose.opacity(0.08),.cloud],startPoint:.top,endPoint:.bottom).ignoresSafeArea())
        .sheet(isPresented:$edit) {
            VStack(spacing:12) {
                FlowHeader(title:"Energy today")
                ChargeGraphic(value:Int(score),size:78)
                Slider(value:$score,in:0...100,step:1).accessibilityLabel("Energy")
                FloAction("Save",id:"save-energy") {
                    var e=entry
                    e.energy=Int(score)
                    journal.setEntry(e,on:today)
                    edit=false
                }
                Button("Remove entry",role:.destructive) {
                    var e=entry
                    e.energy=nil
                    journal.setEntry(e,on:today)
                    edit=false
                }
            }.padding().presentationDetents([.height(395)])
        }
        .fullScreenCover(item:$action){PanelContent(panel:$0)}
        .alert("About your battery",isPresented:$explanation) {Button("OK",role:.cancel){}}
            message:{Text("You choose a number from 0 to 100 to describe how you feel. Sleep time and activity appear alongside your answers. No score is calculated from your health data.")}
    }
}

struct CycleExplainer:View {
    @EnvironmentObject private var journal:Journal
    @State private var choice:FloPanel?
    private var days:Int? {journal.history.nextStart.map{journal.selected.distance(to:$0)}}
    private var title:String {
        if journal.book.periods.contains(journal.selected.ordinal){return "Your period"}
        if let days,journal.prefs.forecasts,days>=0 && days<=7 {return "Your period is close"}
        return "Where you are in your cycle"
    }
    var body:some View {
        VStack(spacing:0) {
            FlowHeader(title:"")
            ScrollView {
                VStack(spacing:18) {
                    ZStack {
                        Circle().stroke(Color.quiet,lineWidth:13)
                        Circle().trim(from:0,to:0.23).stroke(Color.rose,style:StrokeStyle(lineWidth:13,lineCap:.round)).rotationEffect(.degrees(-90))
                        Circle().trim(from:0.51,to:0.68).stroke(Color.lagoon,style:StrokeStyle(lineWidth:13,lineCap:.round)).rotationEffect(.degrees(-90))
                        if let day=journal.history.nthDay(journal.selected) {
                            Text("Day \(day)").font(.headline)
                        } else {Text("Cycle").bold()}
                    }.frame(width:117,height:117)
                    Text(title).floHeading(26).multilineTextAlignment(.center)
                    VStack(alignment:.leading,spacing:18) {
                        Text("The first day you mark as a period starts a new cycle. Later, your calendar counts the days between those starts.")
                        if journal.prefs.adapt && !journal.history.lengths.isEmpty {
                            Text("Your recent cycles have a median length of \(journal.history.typical) days. The estimate can change when you log another date.")
                        } else {
                            Text("Your calendar uses the cycle length in your settings. After you log more dates you can choose to use your own history.")
                        }
                        Text("Calendar estimates cannot confirm ovulation or be used as contraception.").fontWeight(.medium)
                        Text("Choose what you want to focus on now.")
                    }.padding(.horizontal,24).lineSpacing(4)
                    VStack(spacing:0) {
                        row("Explore your current symptoms",.chat("Symptoms"),"symptom-chat")
                        row("Understand your energy",.battery(false),"battery-guide")
                        row("Record symptoms or mood",.logging("Mood"),"mood-guide")
                        row("Your cycle and dates",.article("cycle"),"guide-cycle")
                        row("A change in your cycle",.article("irregular"),"guide-irregular")
                    }.padding(.horizontal,20).padding(.vertical,15).background(Color.cloud)
                }
            }
        }.background(Color.paper)
            .fullScreenCover(item:$choice){PanelContent(panel:$0)}
    }
    private func row(_ title:String,_ target:FloPanel,_ id:String)->some View {
        Button { choice=target } label:{
            MoreRow(title:title,icon:"arrow.up.right",color:.rose).padding(.vertical,10)
        }.buttonStyle(.plain).accessibilityIdentifier(id)
    }
}
