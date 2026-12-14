import SwiftUI

private struct HelpTopic:Identifiable {
    let label:String
    let icon:String
    let questions:[(String,String)]
    var id:String {label}
    static let topics:[Self]=[
        HelpTopic(label:"Getting Started",icon:"sparkles",questions:[
            ("Where do I begin?","Open the Today tab and tap Log period. Select days on the calendar or tap a day to change the selection. Review before you confirm. You can start with symptoms alone."),
            ("Can I explore first?","A sample journal uses invented entries. It has its own pretend Health connection and gives you a way to try out the views. To start fresh, delete only the sample journal from Manage my data.")]),
        HelpTopic(label:"Account & Data",icon:"person.crop.rectangle",questions:[
            ("Where is my journal stored?","On this device. The journal is excluded from device backups. Removing the app can remove the only copy. There is no cloud restore."),
            ("Can I export a summary?","Choose Report for a visit in Settings. Check the period and the entries included in the preview. When you tap Share you decide where a copy goes.")]),
        HelpTopic(label:"Using the app",icon:"iphone",questions:[
            ("How do I read a graph?","Choose Graphs & reports. Select a measure and choose the time window to compare dated points. Days with no data are gaps."),
            ("How can I hide categories?","In Settings choose Hide content, then Entry categories. You can restore categories without deleting your history.")]),
        HelpTopic(label:"Plans & billing",icon:"creditcard",questions:[
            ("Am I paying for this journal?","No. All plans and transactions in OpenFlo are examples. The plan page makes no purchase, collects no payment information and cannot cancel a subscription made elsewhere."),
            ("How can I stop a trial reminder?","The reminder in the trial preview only changes the illustrated timeline. It does not schedule a charge or send email.")]),
        HelpTopic(label:"Troubleshooting",icon:"wrench.and.screwdriver.fill",questions:[
            ("Why are reminders missing?","Check your schedule, your phone’s notification settings and Focus mode. Signed-out journals suspend reminders. No alerts are sent from a test journal."),
            ("Why do I see no steps?","Step counts depend on permission and the data available on your phone. Use Review today’s steps on the Health page. Saving an entry is a separate choice.")]),
        HelpTopic(label:"Privacy",icon:"lock.shield",questions:[
            ("How can I keep my entries private?","Open Settings and choose Access code. Choose and confirm a new code. Keep your device locked when it’s out of sight."),
            ("What is visible outside the app?","A generic widget opens the journal. A Live Activity can show a timer. A custom alert or a report you share may contain personal details. Review each before using it.")]),
        HelpTopic(label:"General Questions",icon:"questionmark.bubble",questions:[
            ("Are cycle dates certain?","Future dates are estimates based on past entries and settings. They can be wrong. Do not use them for contraception. For individual health questions, speak with a qualified healthcare professional."),
            ("Can I ask a live person here?","Messages and guided questions are local writing prompts. They are not monitored. The community is a demonstration with invented people.")]),
        HelpTopic(label:"For Partners",icon:"person.2.fill",questions:[
            ("What does the partner see?","The partner preview uses a second fictional profile on this phone. You control which invented examples appear in the preview. No one is contacted."),
            ("How do I end a connection?","Open Partner. You can discard a pending invitation or unlink the demonstration profile. Your own journal stays on the device.")])
    ]
}

struct HelpCenter:View {
    @State private var query=""
    @State private var loading=true
    @State private var contact=false
    private var matches:[HelpTopic] {
        let term=query.trimmingCharacters(in:.whitespacesAndNewlines)
        return HelpTopic.topics.filter{ topic in
            term.isEmpty || topic.label.localizedCaseInsensitiveContains(term) || topic.questions.contains{$0.0.localizedCaseInsensitiveContains(term) || $0.1.localizedCaseInsensitiveContains(term)}
        }
    }
    var body:some View {
        Group {
            if loading {ProgressView("Opening offline help…").accessibilityIdentifier("help-loading")}
            else {
                ScrollView {
                    VStack(spacing:0) {
                        HStack {FloWordmark();Spacer();Text("English (US)").font(.footnote);Image(systemName:"globe")}.padding(.horizontal,17).padding(.bottom,12)
                        VStack(alignment:.leading,spacing:18) {
                            Text("How can we help you?").floHeading(26)
                            InlineSearch(query:$query,prompt:"What would you like to find?",id:"help-search").background(Color.paper,in:.rect(cornerRadius:9))
                        }.padding(.horizontal,17).padding(.vertical,35).background(Color.lavender.opacity(0.12))
                        LazyVGrid(columns:[GridItem(.flexible()),GridItem(.flexible())],spacing:11) {
                            ForEach(matches){topic in
                                NavigationLink {
                                    List {
                                        ForEach(topic.questions.indices,id:\.self){ i in
                                            let answer=topic.questions[i]
                                            DisclosureGroup {Text(answer.1).lineSpacing(4).padding(.vertical,12)} label:{Text(answer.0).font(.headline)}
                                        }
                                    }.navigationTitle(topic.label)
                                } label:{
                                    VStack(spacing:14) {
                                        SoftIcon(symbol:topic.icon,color:.lagoon,size:56)
                                        Text(topic.label).font(.headline).multilineTextAlignment(.center).lineLimit(3).minimumScaleFactor(0.8)
                                    }.padding(6).frame(maxWidth:.infinity,minHeight:144).background(Color.raisedPaper,in:.rect(cornerRadius:12))
                                        .shadow(color:.black.opacity(0.06),radius:7)
                                }.buttonStyle(.plain).accessibilityIdentifier("help-"+topic.label)
                            }
                        }.padding(16)
                        if matches.isEmpty {Text("No matching topic. Try a shorter phrase.").foregroundStyle(.secondary)}
                        VStack(spacing:17) {
                            Text("Didn’t find the answer?").floHeading(26)
                            FloAction("Contact & support",id:"help-contact",compact:true){contact=true}
                        }.padding(.vertical,68)
                        VStack(spacing:18) {
                            NavigationLink("About us"){AboutJournal()}
                            NavigationLink("Privacy policy"){PrivacyAnswers()}
                            NavigationLink("How this study works"){MissionPage(kind:0)}
                            FloWordmark()
                            Text("OpenFlo · Offline help").font(.footnote)
                        }.padding(.vertical,44).frame(maxWidth:.infinity).background(Color.quiet).foregroundStyle(.primary).font(.callout.bold())
                    }
                }.scrollDismissesKeyboard(.immediately)
            }
        }.navigationTitle("Help").navigationBarTitleDisplayMode(.inline)
        .task {
            #if DEBUG
            if ProcessInfo.processInfo.arguments.contains("-flo-study") && ProcessInfo.processInfo.arguments.contains("-slow-materials") {
                try? await Task.sleep(for:.seconds(2.1))
            }
            #endif
            await Task.yield()
            if !Task.isCancelled {loading=false}
        }
        .sheet(isPresented:$contact) {SupportDraft()}
    }
}

private struct SupportDraft:View {
    @State private var area="Account & Data"
    @State private var detail=""
    var body:some View {
        NavigationStack {
            Form {
                Section {
                    Text("There’s no connected support desk in this build. You can prepare a report and choose where to share it.")
                    Picker("Topic",selection:$area){ ForEach(HelpTopic.topics){ Text($0.label).tag($0.label) } }
                    TextField("What did you expect to happen?",text:$detail,axis:.vertical).lineLimit(4...10)
                } footer:{ Text("Leave out personal information, access codes and journal entries. Nothing is sent automatically.") }
                Section {
                    ShareLink(item:"OpenFlo · \(area)\n\(detail)") {Label("Review sharing options",systemImage:"square.and.arrow.up")}
                        .disabled(detail.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty)
                }
            }.navigationTitle("Support draft").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement:.cancellationAction){CloseFlo()} }
        }
    }
}

struct AboutJournal:View {
    @State private var plan=false
    @EnvironmentObject var journal:Journal
    private static let items:[(String,String,Int,String)]=[
        ("Our mission & values","Make it easier to notice patterns and ask good questions.",0xe9dcd9,"person.2.fill"),
        ("Sources & research","See how to check the information in your journal.",0x106e70,"books.vertical.fill"),
        ("Privacy & security","Your choices about the data kept on this device.",0xffd9ba,"lock.shield.fill"),
        ("Plan preview","Explore an example membership without starting a subscription.",0xff5577,"gift.fill")
    ]
    var body:some View {
        ScrollView {
            VStack(spacing:11) {
                ForEach(Self.items.indices,id:\.self){i in
                    Group {
                        if i==3 {Button {plan=true} label:{tile(i)}}
                        else {
                            NavigationLink {
                                if i==2 {PrivacyAnswers()} else {MissionPage(kind:i)}
                            } label:{tile(i)}
                        }
                    }.buttonStyle(.plain).accessibilityIdentifier("about-\(i)")
                }
            }.padding(.horizontal,15)
        }.navigationTitle("About OpenFlo").navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented:$plan){PlanPreview {choice in journal.book.profile.planName=choice;plan=false}}
    }
    private func tile(_ i:Int)->some View {
        let entry=Self.items[i]
        return VStack(alignment:.leading,spacing:12) {
            Text(entry.0).floHeading(25)
            Text(entry.1).font(.callout).fixedSize(horizontal:false,vertical:true)
            HStack(alignment:.top) {
                Text("Read more  ›").font(.subheadline.bold())
                Spacer()
                ZStack {
                    Bloom(shade:i==3 ? .white:.rose,petals:7).frame(width:115,height:115).offset(x:34,y:20)
                    Image(systemName:entry.3).symbolRenderingMode(.palette).foregroundStyle(.white,Color.night)
                        .font(.system(size:75,weight:.semibold)).shadow(color:.black.opacity(0.16),radius:5,y:2)
                }.frame(width:142,height:96)
            }
        }.padding(17).frame(maxWidth:.infinity,minHeight:224,alignment:.topLeading)
            .foregroundStyle(i.isMultiple(of:2) ? Color.black:.white)
            .background(Color(rose:entry.2),in:.rect(cornerRadius:15)).clipShape(.rect(cornerRadius:15))
    }
}

private struct MissionPage:View {
    let kind:Int
    var body:some View {
        ScrollView {
            VStack(alignment:.leading,spacing:23) {
                Text(kind==0 ? "A private place to notice what changes.":"Start with a question. Check the source.").floHeading(34).multilineTextAlignment(.center)
                if kind==0 {
                    Text("OpenFlo is an independent design study of a cycle journal. It has no connection to Flo Health.").font(.title3)
                    Text("Your entries belong to you.").font(.headline)
                    Text("Write down how you feel or skip a day. Explore your history at your own pace. A missing entry stays unknown. You can choose which categories to display, correct past entries, turn off estimates and remove your journal.")
                    Text("Where the examples end").font(.headline)
                    Text("Pairing, online accounts, memberships and conversations are local demonstrations. Fictional profiles make it possible to try these interactions without sending real health data.")
                } else {
                    Text("The short lessons are original summaries for general information. They are not a clinical assessment. A qualified healthcare professional can help with questions specific to you.")
                    Text("Public information from the NHS").font(.headline)
                    ForEach([JournalSources.periods,JournalSources.changes,JournalSources.method,JournalSources.pregnancy,JournalSources.tests],id:\.self){link in
                        if let url=URL(string:link){Link(url.pathComponents.last?.replacingOccurrences(of:"-",with:" ").capitalized ?? link,destination:url)}
                    }
                }
            }.lineSpacing(5).padding(20)
        }.navigationTitle(kind==0 ? "Our mission & values":"Source material").navigationBarTitleDisplayMode(.inline)
    }
}
