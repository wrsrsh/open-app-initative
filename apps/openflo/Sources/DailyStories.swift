import SwiftUI

struct StoryTarget: Identifiable {
    let id:String
}

struct JournalStory: Identifiable {
    let id:String
    let topic:String
    let title:String
    let color:Color
    let icon:String
    let slides:[String]
    let article:String
    static let all: [JournalStory] = [
        .init(id:"patterns",topic:"Patterns",title:"What changes over time?",color:Color(rose:0xffd28f),icon:"sparkles",
              slides:["Start with a feeling you recognize. On a day you notice it, add a tag. On other days, you can leave a note about how you felt.",
                      "Check the dates in your history. A blank day says only that you didn’t log anything. It can’t tell you how you felt."],article:"patterns"),
        .init(id:"period",topic:"Period care",title:"A place for period questions",color:Color(rose:0xffafbd),icon:"drop.fill",
              slides:["Note the first day of your period. If you have questions about a product you use, jot down its name while you remember it.",
                      "Keep a list of questions for a clinician. A few specific dates can help you explain what changed."],article:"visit"),
        .init(id:"energy",topic:"Self-care",title:"Name your energy today",color:Color(rose:0xb2d7fa),icon:"sun.max.fill",
              slides:["Give your energy a number that makes sense to you. This is a personal reflection. There’s no best score.",
                      "Compare your answers over a few days. What did a high-energy day have in common with a quiet one?"],article:"sleep"),
        .init(id:"cycle",topic:"Your cycle",title:"How do I count a cycle?",color:Color(rose:0x90e3d7),icon:"calendar",
              slides:["The day your period starts is day one. A cycle lasts until the day before the next period starts.",
                      "Your own dates can vary. An estimate on the calendar cannot confirm ovulation or help you avoid pregnancy."],article:"cycle"),
        .init(id:"writing",topic:"Reflection",title:"A one-minute diary",color:Color(rose:0xe6c1fc),icon:"pencil.and.scribble",
              slides:["Try this starter. “If I had five more minutes today, I would…”",
                      "Write one sentence about something you tried. Next week, see whether you’d like to do it again."],article:"diary"),
        .init(id:"rest",topic:"Sleep",title:"What shape was last night?",color:Color(rose:0xbcb7fb),icon:"moon.stars.fill",
              slides:["Try describing last night in three words. Write them alongside your sleep time.",
                      "A number offers one piece of a night. Your notes can say what a chart can’t."],article:"sleep"),
        .init(id:"prepare",topic:"Appointments",title:"Before a visit",color:Color(rose:0xf8b288),icon:"list.clipboard",
              slides:["What question would you most like to ask? Move it to the top of your list.",
                      "Check your report before choosing to share it. You can simply use the dates as a reminder."],article:"visit")
    ]
    static func get(_ id:String) -> JournalStory {all.first{$0.id==id} ?? all[0]}
}

struct DailyRail: View {
    @EnvironmentObject private var journal:Journal
    let compact:Bool
    let show:(String)->Void
    private var mid:Bool {
        guard let next=journal.history.nextStart, journal.prefs.forecasts else {return false}
        return journal.selected.distance(to:next)>8 && !journal.book.periods.contains(journal.selected.id)
    }
    private var width:CGFloat { compact ? 87:97 }
    var body: some View {
        VStack(alignment:.leading,spacing:10) {
            HStack(spacing:3) {
                Text("My daily insights").font(.system(size:16,weight:.bold))
                Text("· \(journal.selected==journal.today ? "Today":journal.selected.formatted("MMM d"))")
                    .font(.system(size:15,weight:.medium))
            }
            ScrollView(.horizontal) {
                HStack(spacing:8) {
                    if (compact || mid) && journal.selected<=journal.today {
                        Button {show("log")} label:{
                            VStack(spacing:7) {
                                HStack(spacing:-7) {
                                    let icons=Array(journal.selectedEntry.tags.sorted().prefix(3))
                                    if icons.isEmpty {Text("Log your symptoms").font(.caption.bold())}
                                    ForEach(icons,id:\.self){Text(TagShelf.icon($0)).font(.title2)}
                                }
                                Image(systemName:"plus.circle.fill").font(.system(size:28)).foregroundStyle(Color.rose)
                            }.frame(width:width,height:width*1.23).background(Color.raisedPaper,in:.rect(cornerRadius:12))
                        }.buttonStyle(.plain).accessibilityLabel("Log symptoms").accessibilityIdentifier("rail-log")
                    }
                    ForEach(JournalStory.all) { s in
                        Button {show(s.id)} label:{
                            VStack(spacing:5) {
                                Text(s.title).font(.system(size:13,weight:.bold,design:.rounded))
                                    .lineLimit(3).minimumScaleFactor(0.74).multilineTextAlignment(.center)
                                    .foregroundStyle(Color(rose:0x291c28)).frame(height:47)
                                Image(systemName:s.icon).font(.system(size:27,weight:.medium))
                                    .foregroundStyle(Color(rose:0x80476b)).padding(7)
                                    .background(.white.opacity(0.62),in:Circle())
                            }.padding(5).frame(width:width-6,height:width*1.23-6)
                                .background(s.color.gradient,in:.rect(cornerRadius:11))
                                .padding(3).overlay(RoundedRectangle(cornerRadius:14).stroke(journal.prefs.read.contains("story-"+s.id) ? Color.secondary.opacity(0.35):Color.rose,lineWidth:1.6))
                        }.buttonStyle(.plain).accessibilityIdentifier("story-"+s.id)
                    }
                }.padding(.vertical,2).padding(.horizontal,1)
            }.scrollIndicators(.hidden).scrollClipDisabled()
        }
    }
}

struct StoryViewer: View {
    @EnvironmentObject private var journal:Journal
    @Environment(\.dismiss) private var dismiss
    let storyID:String
    @State private var index=0
    @State private var options=false
    @State private var article=false
    @State private var paused=false
    @Environment(\.scenePhase) private var phase
    @Environment(\.accessibilityReduceMotion) private var reduce
    private var story:JournalStory {JournalStory.get(storyID)}
    private var token:String {"story-"+story.id}
    private var saved:Bool {journal.prefs.saved.contains(token)}
    private var count:Int {story.slides.count+1}
    private func next() {
        if index+1<count { withAnimation(.easeOut(duration:0.19)){index+=1} }
        else {journal.book.profile.read.insert(token);dismiss()}
    }
    private func previous(){if index>0 {index-=1}}
    var body:some View {
        VStack(spacing:9) {
            VStack(spacing:12) {
                HStack(spacing:4) {ForEach(0..<count,id:\.self){ n in Capsule().fill(.black.opacity(n<=index ? 0.65:0.12)).frame(height:3)} }
                HStack {
                    Text(story.topic.uppercased()).font(.caption2.bold())
                    Spacer()
                    CircleButton(paused ? "play.fill":"pause.fill",paused ? "Resume":"Pause",id:"story-pause"){paused.toggle()}
                    CircleButton("ellipsis","Manage your daily insights",id:"story-menu"){options=true}
                    CloseFlo()
                }
                VStack(alignment:.leading,spacing:18) {
                    Label("Journal guide",systemImage:"book.closed.fill").font(.subheadline.bold())
                        .padding(8).background(.white.opacity(0.56),in:Capsule())
                    Text(index==0 ? story.title:story.topic).floHeading(index==0 ? 34:26)
                    if index>0 {
                        Text(story.slides[index-1]).font(.system(size:21,weight:.medium,design:.rounded)).lineSpacing(5)
                            .fixedSize(horizontal:false,vertical:true)
                    }
                    Spacer(minLength:8)
                    ZStack {
                        Bloom(shade: .white.opacity(0.68),petals:7).rotationEffect(.degrees(14*Double(index)))
                        Image(systemName:story.icon).resizable().scaledToFit().padding(38)
                            .foregroundStyle(Color(rose:0x9b4464)).rotationEffect(.degrees(-14))
                    }.frame(maxWidth:.infinity,maxHeight:225).accessibilityHidden(true)
                    Spacer(minLength:0)
                }.frame(maxWidth:.infinity,alignment:.leading).padding(14)
                    .contentShape(Rectangle()).onTapGesture(coordinateSpace:.local){ value in
                        if value.x<78 {previous()} else {next()}
                    }.accessibilityIdentifier("story-page-\(index)")
            }
            .foregroundStyle(Color(rose:0x1e1924))
            .padding(15).background(index==0 ? story.color:Color(rose:0xfff5f2),in:.rect(cornerRadius:17))
            .gesture(DragGesture(minimumDistance:42).onEnded { value in
                if value.translation.height < -50 {article=true}
                else if value.translation.width>0 {previous()} else {next()}
            })
            HStack {
                CircleButton("chevron.left","Previous",id:"story-previous"){previous()}.disabled(index==0)
                Spacer()
                Button { article=true } label:{
                    Label("Swipe up",systemImage:"chevron.up").font(.subheadline.bold()).padding(.vertical,10)
                        .padding(.horizontal,20).foregroundStyle(.black).background(.white,in:Capsule())
                }.accessibilityIdentifier("story-read")
                Spacer()
                CircleButton(index+1==count ? "checkmark":"chevron.right","Next",id:"story-next"){next()}
            }.foregroundStyle(.white)
        }
        .background(Color.black.ignoresSafeArea())
        .task(id:"\(index)-\(paused)-\(options)-\(article)-\(phase == .active)") {
            guard !paused,!options,!article,!reduce,phase == .active,!UIAccessibility.isVoiceOverRunning else {return}
            do {try await Task.sleep(for:.seconds(12));next()} catch {}
        }
        .sheet(isPresented:$options) {
            VStack(spacing:20) {
                FlowHeader(title:"Daily insights")
                Button {
                    if saved {journal.book.profile.saved.remove(token)} else {journal.book.profile.saved.insert(token)}
                    options=false
                } label:{
                    Label(saved ? "Remove bookmark":"Bookmark story",systemImage:saved ? "bookmark.fill":"bookmark")
                        .frame(maxWidth:.infinity,alignment:.leading).padding().background(Color.quiet,in:.rect(cornerRadius:12))
                }.buttonStyle(.plain).accessibilityIdentifier("story-bookmark")
                Spacer()
            }.padding(.horizontal,16).presentationDetents([.height(194)])
        }
        .fullScreenCover(isPresented:$article){PanelContent(panel:.article(story.article))}
    }
}

struct CheckInDeck:View {
    @EnvironmentObject private var journal:Journal
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var step=0
    @State private var responses=[String:Bool]()
    @State private var tilt:CGFloat=0
    private let questions=["Have you taken a break today?","Have you noticed any cramps?"]
    private let keys=["Break","Cramps"]
    private let colors=[Color(rose:0x0a91c8),Color(rose:0xbc399c),Color(rose:0xa570de)]
    @Environment(\.colorScheme) private var scheme
    private var base:Color { scheme == .dark ? .paper : Color(rose:0xfff1e9) }
    private func answer(_ yes:Bool) {
        guard step<2 else{return}
        responses[keys[step]]=yes
        if step==1 {
            var entry=journal.selectedEntry
            entry.checkIn.merge(responses,uniquingKeysWith:{_,new in new})
            if yes {entry.tags.insert("Cramps");entry.tags.remove("Everything is fine")}
            else {entry.tags.remove("Cramps")}
            journal.setEntry(entry,on:journal.selected)
        }
        withAnimation(reduce ? nil:.spring(duration:0.4)) {tilt=0;step+=1}
    }
    var body:some View {
        ZStack {
            LinearGradient(colors:step==2 ? [colors[2],Color(rose:0xe093ce),Color(rose:0xbf5fa6)]
                           : [base,colors[step].opacity(0.10),colors[step].opacity(0.52)],
                           startPoint:.top,endPoint:.bottom).ignoresSafeArea()
            VStack(spacing:23) {
                HStack {CloseFlo();Spacer()}.overlay { FloWordmark() }
                if step<2 {
                    ZStack {
                        RoundedRectangle(cornerRadius:20).fill(colors[(step+1)%3]).padding(.horizontal,34).offset(y:12)
                        VStack(spacing:15) {
                            Text(step==0 ? "Well-being":"Symptoms").font(.footnote.bold()).padding(9).background(.white.opacity(0.18),in:.capsule)
                            Spacer()
                            CheckInIllustration(page:step)
                                .frame(maxWidth:337,maxHeight:295).clipped()
                            Text(step==0 ? "Rest":"Discomfort").font(.callout.weight(.medium))
                            Text(questions[step]).floHeading(28).multilineTextAlignment(.center).padding(.horizontal)
                            Spacer()
                        }.foregroundStyle(.white).padding(.vertical,24).frame(maxWidth:.infinity)
                            .background(colors[step].gradient,in:.rect(cornerRadius:21)).id(step)
                            .accessibilityIdentifier("checkin-card-\(step)")
                            .rotationEffect(.degrees(tilt/20)).offset(x:tilt)
                            .gesture(DragGesture().onChanged{tilt=$0.translation.width}.onEnded{
                                if abs($0.translation.width)>90 {answer($0.translation.width>0)}
                                else {withAnimation {tilt=0}}
                            })
                    }
                    HStack(spacing:20) {
                        ForEach([false,true],id:\.self) {yes in
                            Button {answer(yes)} label:{
                                Label(yes ? "Yes":"No",systemImage:yes ? "checkmark":"xmark")
                                    .font(.headline).frame(maxWidth:.infinity,minHeight:48).background(Color.raisedPaper,in:Capsule())
                            }.buttonStyle(.plain).accessibilityIdentifier(yes ? "checkin-yes":"checkin-no")
                        }
                    }.padding()
                } else {
                    Spacer()
                    CheckInIllustration(page:2)
                        .frame(maxWidth:480,maxHeight:410)
                    Text("Check-in done!").floHeading(28).foregroundStyle(.white)
                    Text("Your answers are saved for \(journal.selected.formatted("MMM d")).").foregroundStyle(.white)
                    Spacer()
                    Button {dismiss()} label: {
                        Text("Close").font(.headline).foregroundStyle(Color.night)
                            .frame(maxWidth:.infinity,minHeight:50).background(.white,in:Capsule())
                    }.buttonStyle(.plain).accessibilityIdentifier("checkin-done").padding(.bottom)
                }
            }.padding(.horizontal,16)
        }
    }
}
