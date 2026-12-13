import SwiftUI

struct TopicChoice:Identifiable {
    let id:String
    let description:String
    let icon:String
    let tone:Color
    static let list:[TopicChoice] = [
        .init(id:"Digestive health",description:"Write down when you notice a change",icon:"circle.hexagongrid",tone:.rose),
        .init(id:"Cycle dates",description:"Find your dates and see how estimates work",icon:"calendar",tone:.lagoon),
        .init(id:"Energy",description:"Review your battery and sleep entries",icon:"bolt.heart",tone:.lagoon),
        .init(id:"Intimacy",description:"Collect questions to bring to your next visit",icon:"heart.fill",tone:.rose),
        .init(id:"Cramps",description:"Describe what you felt and where",icon:"figure.stand",tone:.lavender),
        .init(id:"Headaches",description:"Make a record of timing and location",icon:"person.fill",tone:.rose),
        .init(id:"Skin",description:"Compare notes with a previous entry",icon:"face.smiling",tone:.journalBlue),
        .init(id:"Mood",description:"Think back over how you felt this week",icon:"leaf.fill",tone:.lagoon),
        .init(id:"Symptoms",description:"Organize a question for a clinician",icon:"list.clipboard",tone:.rose)
    ]
}
struct InboxScreen:View {
    @EnvironmentObject var journal:Journal
    @State private var target:FloPanel?
    @State private var directory=false
    private var choices:[TopicChoice] {
        TopicChoice.list.filter {item in journal.book.chats[item.id] != nil || TopicChoice.list.prefix(4).contains(where:{$0.id==item.id})}
    }
    var body:some View {
        VStack(spacing:0) {
            HStack {
                Button {target = .settings} label:{Avatar()}.accessibilityIdentifier("message-profile")
                Spacer()
                CircleButton("square.and.pencil","Start a new chat",id:"new-chat"){directory=true}
            }.padding(.horizontal,16).frame(height:54).overlay{Text("Messages").font(.headline)}
            ScrollView {
                ForEach(choices) { item in
                    Button {target = .chat(item.id)} label:{
                        HStack(alignment:.top,spacing:12) {
                            Image(systemName:item.icon)
                                .font(.system(size:25, weight:.semibold))
                                .foregroundStyle(item.tone)
                                .frame(width:52,height:52)
                                .background(item.tone.mix(with:.white,by:0.76),in:Circle())
                                .accessibilityHidden(true)
                            VStack(alignment:.leading,spacing:5) {
                                Text(item.id).font(.headline)
                                Text(journal.book.chats[item.id]?.last?.text ?? item.description)
                                    .font(.subheadline).foregroundStyle(.secondary).lineLimit(2).multilineTextAlignment(.leading)
                            }
                            Spacer()
                            VStack(spacing:16) {
                                Text(journal.book.chats[item.id] == nil ? "Guide":"Saved").font(.caption2).foregroundStyle(.secondary)
                                if !journal.prefs.read.contains("chat-"+item.id) {
                                    Circle().fill(Color.rose).frame(width:9,height:9)
                                }
                            }
                        }.padding(.horizontal,15).padding(.vertical,10).contentShape(.rect)
                    }.buttonStyle(.plain).accessibilityIdentifier("thread-"+item.id)
                }
            }
        }.background(Color.paper)
            .sheet(isPresented:$directory){AssistantDirectory()}
            .fullScreenCover(item:$target){PanelContent(panel:$0)}
    }
}

struct AssistantDirectory:View {
    @State private var target:TopicChoice?
    var body:some View {
        NavigationStack {
            ScrollView {
                ForEach(TopicChoice.list.dropFirst(3)) {item in
                    Button {target=item} label:{
                        HStack(alignment:.top,spacing:14) {
                            SoftIcon(symbol:item.icon,color:item.tone,size:58)
                            VStack(alignment:.leading,spacing:5) {
                                Text(item.id).font(.headline)
                                Text(item.description).font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.leading)
                                Label("About 2 min",systemImage:"clock").font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            Image(systemName:"chevron.right").foregroundStyle(.secondary)
                        }.padding().contentShape(.rect)
                    }.buttonStyle(.plain).accessibilityIdentifier("start-chat-"+item.id)
                    Divider().padding(.leading,82)
                }
                VStack(spacing:16) {
                    HStack(spacing:-22) {
                        ForEach(0..<3,id:\.self) {i in
                            Bloom(shade:[Color.rose,.lavender,.orange][i]).frame(width:116).rotationEffect(.degrees(Double(i)*23))
                        }
                    }
                    Text("A moment for your questions").floHeading(21)
                    Text("Use private journal prompts to prepare for a conversation with a professional.").multilineTextAlignment(.center)
                    NavigationLink {AssistantInfo()} label:{
                        Text("How Assistant works").font(.headline).foregroundStyle(.white).padding(15).background(.black,in:.capsule)
                    }.accessibilityIdentifier("how-assistant-works")
                }.padding(25).background(LinearGradient(colors:[.clear,Color.lavender.opacity(0.19)],startPoint:.top,endPoint:.bottom))
            }
            .navigationTitle("Start a new chat").navigationBarTitleDisplayMode(.inline)
            .toolbar {ToolbarItem(placement:.cancellationAction) { CloseFlo() }}
        }.fullScreenCover(item:$target) {JournalConversation(topic:$0.id)}
    }
}

struct AssistantInfo:View {
    var body:some View {
        ScrollView {
            VStack(alignment:.leading,spacing:19) {
                PetalMark().fill(Color.rose,style:FillStyle(eoFill:true)).frame(width:80,height:80).frame(maxWidth:.infinity)
                Text("Journal Assistant").floHeading(28)
                Text("Your answers pick the next question from a set of prompts on your device. You can review dates and prepare a note to take to a visit. Nobody else is reading or replying to this chat.")
                Text("What a journal can do").floHeading(21)
                Text("• Keep track of what you felt and when.\n\n• Put sleep time next to a day’s energy entry.\n\n• Collect questions along with dates from your history.")
                Text("What it can’t do").floHeading(21)
                Text("This assistant cannot examine you, diagnose a condition, decide whether symptoms are serious, or recommend treatment. A qualified clinician can help with medical questions. If you need emergency help, contact local emergency services.")
                Text("Your choices are private").floHeading(21)
                Text("Chat answers are saved with your journal on this device. You can leave at any time or clear a conversation in its menu. Your messages are excluded from the printable report and partner preview.")
            }.padding(24).lineSpacing(5).frame(maxWidth:.infinity,alignment:.leading)
        }.navigationTitle("How Assistant works").navigationBarTitleDisplayMode(.inline)
    }
}

struct JournalConversation:View {
    let topic:String
    @State private var info=false
    @State private var clear=false
    @State private var opening=true
    @EnvironmentObject var journal:Journal
    var body:some View {
        VStack(spacing:0) {
            HStack {
                CloseFlo()
                Spacer()
                Menu {
                    Button("How Assistant works") {info=true}
                    Button("Clear conversation",role:.destructive){clear=true}
                } label:{Image(systemName:"ellipsis").frame(width:44,height:44)}
                    .accessibilityIdentifier("chat-menu")
            }.overlay {
                HStack {PetalMark().fill(Color.rose,style:FillStyle(eoFill:true)).frame(width:26,height:26);Text("OpenFlo").font(.headline)}
            }.padding(.horizontal,6)
            Divider()
            if opening {
                HStack {
                    ProgressView().padding(17).background(Color.quiet,in:.capsule)
                        .accessibilityIdentifier("chat-opening")
                    Spacer()
                }.padding(14)
                Spacer()
            } else {ConversationThread(topic:topic,battery:false)}
        }.background(Color.paper)
            .task(id:topic) {
                if journal.testing && ProcessInfo.processInfo.arguments.contains("-slow-materials") {
                    try? await Task.sleep(for:.seconds(2.2))
                }
                if !Task.isCancelled {opening=false}
            }
            .sheet(isPresented:$info) {NavigationStack{AssistantInfo().toolbar{ToolbarItem(placement:.cancellationAction){CloseFlo()}}}}
            .alert("Delete this conversation?",isPresented:$clear) {
                Button("Clear",role:.destructive) {journal.book.chats.removeValue(forKey:topic)}
                Button("Cancel",role:.cancel){}
            }
    }
}

struct ConversationThread:View {
    @EnvironmentObject private var journal:Journal
    @Environment(\.dismiss) private var dismiss
    let topic:String
    let battery:Bool
    @State private var info=false
    @State private var answer=Set<String>()
    @State private var panel:FloPanel?
    @State private var reacting=Set<UUID>()
    @State private var pendingQuestion:String?
    private var energy:Bool {topic=="Energy"}
    private var lines:[ChatLine] {journal.book.chats[topic] ?? []}
    private var stage:String {lines.last?.topic ?? "open"}
    private var today:JournalDay {journal.selected}
    private var entry:DayEntry {journal.selectedEntry}
    private var opening:String {
        if energy {return "Hey there! 👋\n\nI’m your Well-Being Battery. I give you a place to put an energy rating next to your daily observations.\n\nHere are a few things you can look back on.\n\n🗓️  Cycle days\n🌙  Sleep\n🌱  Activity\n💭  What you felt\n\nOnly the entries you’ve recorded on this device are used here. You can add notes to remember what mattered to you."}
        return "Hi 👋\n\nLet’s make a note about \(topic.lowercased()). I can help you organize your own observations before a visit. I can’t assess symptoms or make a diagnosis."
    }
    private var energySummary:String {
        let rating=entry.energy.map{"Your rating was \($0)%."} ?? "You haven’t rated your energy yet."
        let sleep=entry.sleep.map{"You logged \(hoursMinutes($0)) of sleep."} ?? "No sleep time is recorded."
        return "\(today.formatted("MMMM d"))\n\n\(rating) \(sleep) These are your observations. They can’t explain why you feel this way."
    }
    private func append(_ reply:String,_ message:String,_ next:String) {
        var result=lines
        result.append(ChatLine(isMine:true,text:reply))
        result.append(ChatLine(isMine:false,text:message,topic:next))
        journal.book.chats[topic]=result
        answer.removeAll()
    }
    private func quick(_ name:String,_ id:String,_ action:@escaping ()->Void)->some View {
        Button(action:action) {
            Text(name).font(.system(size:15,weight:.semibold,design:.rounded)).multilineTextAlignment(.trailing)
                .foregroundStyle(Color.raspberry).padding(.horizontal,16).padding(.vertical,12)
                .background(Color.raisedPaper,in:.capsule)
                .overlay(Capsule().stroke(Color.rose.opacity(0.3)))
        }.buttonStyle(.plain).accessibilityIdentifier(id)
    }
    var body:some View {
        VStack(spacing:0) {
            if battery { ChargeGraphic(value:entry.energy ?? 0,size:76) }
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment:.leading,spacing:12) {
                        if battery {Text("Today").font(.caption).foregroundStyle(.secondary).frame(maxWidth:.infinity)}
                        bubble(opening,mine:false)
                        ForEach(lines) { line in
                            bubble(line.text,mine:line.isMine)
                            if !line.isMine && energy {
                                Button {
                                    if !reacting.insert(line.id).inserted {reacting.remove(line.id)}
                                } label:{
                                    Image(systemName:reacting.contains(line.id) ? "hand.thumbsup.fill":"hand.thumbsup")
                                }.accessibilityLabel("Helpful")
                            }
                        }
                        if let pendingQuestion {
                            bubble(pendingQuestion,mine:true)
                            ProgressView("Reviewing your entries…").font(.callout).accessibilityIdentifier("energy-reading")
                        } else {prompts}
                        Color.clear.frame(height:1).id("latest")
                    }.padding(16)
                }
                .onChange(of:lines.count) {_,n in
                    if n>0 {withAnimation {proxy.scrollTo("latest",anchor:.bottom)}}
                }
                .onChange(of:pendingQuestion) {_,text in
                    if text != nil {withAnimation{proxy.scrollTo("latest",anchor:.bottom)}}
                }
                .onAppear {if !lines.isEmpty {proxy.scrollTo("latest",anchor:.bottom)}}
            }
            controls.padding(.horizontal,16).padding(.bottom,8)
            Button("Private prompts · How Assistant works") {info=true}
                .font(.caption).foregroundStyle(.secondary).padding(.bottom,4)
        }
        .onAppear {journal.book.profile.read.insert("chat-"+topic)}
        .task(id:pendingQuestion) {
            guard let prompt=pendingQuestion else{return}
            try? await Task.sleep(for:.seconds(1.6))
            guard !Task.isCancelled, pendingQuestion==prompt else{return}
            let recent=(0..<7).compactMap{n in journal.book.answer(today.advanced(by:-n)).energy}
            let review=recent.isEmpty ? "You haven’t rated your energy this week." : "You marked your energy on \(recent.count) of the past seven days. The range was \(recent.min() ?? 0)–\(recent.max() ?? 0)%."
            append(prompt,energySummary+"\n\n"+review+"\n\nLook back at days when you felt rested. What did you do on those days? Add a note to help you remember.","reflect")
            pendingQuestion=nil
        }
        .sheet(isPresented:$info) {NavigationStack {AssistantInfo().toolbar {ToolbarItem(placement:.cancellationAction){ CloseFlo(id:"about-close") }}}}
        .fullScreenCover(item:$panel){PanelContent(panel:$0)}
    }
    private func bubble(_ text:String,mine:Bool)->some View {
        Text(text).font(.system(size:16)).lineSpacing(3).padding(13)
            .foregroundStyle(mine ? Color.white:Color.primary)
            .background(mine ? Color.rose:(battery ? .clear:.quiet),in:.rect(cornerRadius:16))
            .frame(maxWidth:315,alignment:mine ? .trailing:.leading)
            .frame(maxWidth:.infinity,alignment:mine ? .trailing:.leading)
    }
    @ViewBuilder private var prompts:some View {
        switch stage {
        case "consent":
            JournalCard(color:.cloud) {
                Text("Before you start").floHeading(23)
                Text("These questions record what you remember. They don’t rule out any medical condition or replace a visit. Contact a professional about symptoms that worry you.")
                Button {info=true} label:{MoreRow(title:"About this chat",icon:"info.circle")}
                    .buttonStyle(.plain).accessibilityIdentifier("about-thread")
            }
        case "location":
            HStack {
                ForEach(["Left","Right","Middle","Other"],id:\.self) { name in
                    Button { answer=[name] } label:{
                        VStack {
                            Image(systemName:"figure.stand").font(.system(size:42,weight:.medium)).foregroundStyle(Color(rose:0xf4aa8e))
                                .overlay {Circle().fill(Color.rose.opacity(0.8)).frame(width:13).offset(x:name=="Left" ? -6:name=="Right" ? 6:0,y:5)}
                            Text(name).font(.caption)
                            Image(systemName:answer.contains(name) ? "checkmark.circle.fill":"circle")
                                .foregroundStyle(answer.contains(name) ? Color.rose:Color.secondary)
                        }.frame(maxWidth:.infinity)
                    }.buttonStyle(.plain).accessibilityIdentifier("location-"+name)
                }
            }.padding(.vertical)
        case "details":
            multi(["Lower back","Legs","A different area","No other area","I’m not sure"])
        case "feeling":
            multi(["Just today","A few days","Longer","I’m not sure"])
        case "review":
            Text("Only your answers are recorded here. They haven’t been evaluated for causes or urgency. You can review them in Messages, or clear the conversation.")
                .font(.callout).lineSpacing(4).padding(17).background(Color(rose:0xffb15c).opacity(0.12),in:.rect(cornerRadius:14))
        case "rate":
            HStack {
                ForEach(1...5,id:\.self) {n in
                    Button {answer=[String(n)]} label:{
                        Image(systemName:answer.contains(String(n)) ? "circle.inset.filled":"circle").font(.title)
                            .foregroundStyle(answer.contains(String(n)) ? Color.rose:Color.secondary)
                            .frame(maxWidth:.infinity)
                    }.buttonStyle(.plain).accessibilityLabel("\(n) of 5").accessibilityIdentifier("rate-\(n)")
                }
            }.frame(minHeight:60)
        default:
            if energy && stage != "done" {
                VStack(alignment:.trailing,spacing:8) {
                    quick("What’s in my journal?","energy-summary"){append("What’s in my journal?",energySummary,"reflect")}
                    quick("How’s my cycle today?","energy-phase") {
                        let day=journal.history.nthDay(today)
                        append("How’s my cycle today?",day.map{"You logged day \($0) of your cycle. Your dates can shift as you record more periods."} ?? "Add a period start date to see the count.","reflect")
                    }
                    quick("What boosts my battery?","energy-boost"){
                        pendingQuestion="What boosts my battery?"
                    }
                }.frame(maxWidth:.infinity,alignment:.trailing)
            }
        }
    }
    private func multi(_ names:[String])->some View {
        VStack(spacing:0) {
            ForEach(names,id:\.self) {name in
                Button {
                    if answer.contains(name) {answer.remove(name)}
                    else {
                        if name=="No other area" || name=="I’m not sure" || stage=="feeling" {answer=[]}
                        else {answer.subtract(["No other area","I’m not sure"])}
                        answer.insert(name)
                    }
                } label:{
                    Label(name,systemImage:answer.contains(name) ? "checkmark.circle.fill":"circle")
                        .frame(maxWidth:.infinity,alignment:.leading).padding(.vertical,14).contentShape(.rect)
                }.buttonStyle(.plain).selectedTrait(answer.contains(name)).accessibilityIdentifier("choice-"+name)
                Divider()
            }
        }
    }
    @ViewBuilder private var controls:some View {
        switch stage {
        case "consent":
            FloAction("I understand and accept",id:"accept-thread") {
                let location=topic=="Cramps" || topic=="Symptoms" || topic=="Headaches"
                append("I understand and accept.",location ? "Where did you notice the sensation?":"How long have you been noticing this?",location ? "location":"feeling")
            }
        case "location":
            FloAction("Send",id:"send-location",enabled:!answer.isEmpty) {append(answer.sorted().joined(separator:", "),"Did you notice it anywhere else?","details")}
        case "details","feeling":
            FloAction("Send",id:"send-details",enabled:!answer.isEmpty) {
                append(answer.sorted().joined(separator:", "),"Your answers are saved with this chat. Keep them handy for a visit.","review")
            }
        case "review":
            FloAction("Continue",id:"review-done") {append("Continue","Did this help you organize your thoughts? Rate from 1 to 5. Your rating stays here.","rate")}
        case "rate":
            HStack {
                Button("Skip"){append("Skip","You can come back to this record whenever you like.","done")}
                FloAction("Send",id:"send-rating",enabled:!answer.isEmpty) {append("\(answer.first ?? "") out of 5","Thanks for taking the time to reflect.","done")}
            }
        case "done","reflect":
            HStack {
                Button("Add note"){panel = .logging("Notes")}.disabled(today>journal.today)
                FloAction("Finish",id:"finish-chat") {dismiss()}
            }
        default:
            if !energy {FloAction("OK",id:"thread-ok"){append("OK","Choose what you would like to record. You can leave at any point.","consent")}}
        }
    }
}
