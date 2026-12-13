import SwiftUI

struct PartnerHome:View {
    @EnvironmentObject private var journal:Journal
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme
    var isModal=false
    @State private var code=false
    @State private var end=false
    @State private var question:Int?
    @State private var article:FloPanel?
    @State private var audience=0
    private var linked:Bool {journal.prefs.exampleInvite?.phase == .linked}
    private var preview:[String] {journal.prefs.exampleInvite?.preview(journal.prefs.partnerTopics) ?? []}
    var body:some View {
        VStack(spacing:0) {
            if isModal { FlowHeader(title:"Partner") }
            else if scheme == .dark && !linked {
                Text("Partner").font(.headline).frame(maxWidth:.infinity,minHeight:45)
                    .background(Color.paper.ignoresSafeArea(edges:.top))
            }
            ScrollView {
                VStack(spacing:16) {
                    if linked {connected} else {welcome}
                }.padding(.bottom,12)
            }.scrollIndicators(.hidden).id(linked)
            if !linked {
                FloAction(journal.prefs.exampleInvite == nil ? "Link your partner":"Review invitation",id:"partner-link"){code=true}
                    .padding(.horizontal,15).padding(.vertical,10).background(.thinMaterial)
            }
        }
        .background(Color.cloud)
        .fullScreenCover(isPresented:$code){InvitationPage()}
        .sheet(isPresented:$end){EndPairing()}
        .fullScreenCover(item:$article){PanelContent(panel:$0)}
    }
    private var title:some View {
        Text("OpenFlo for Partners").floHeading(30)
            .foregroundStyle(LinearGradient(colors:[Color(rose:0xffac39),.rose,.lavender],startPoint:.leading,endPoint:.trailing))
    }
    private var nightWelcome:some View {
        VStack(spacing:22) {
            title.minimumScaleFactor(0.7).lineLimit(1)
            Text("See what you can share").floHeading(24)
            Text("Explore two example profiles on this device.")
                .font(.callout).multilineTextAlignment(.center).padding(.top,9)
            VStack(alignment:.leading,spacing:21) {
                ForEach(["Choose which details are visible to your partner.",
                         "Compare a journal with the shared view.",
                         "Keep personal notes private and stop sharing at any time."],id:\.self) { text in
                    Label(text, systemImage:"checkmark.circle").font(.callout)
                        .fixedSize(horizontal:false,vertical:true)
                }
            }
            Text("What your partner sees").font(.headline).padding(.top,10)
            Group {
                mock(audience == 1)
            }
            .padding(14).background(Color(rose:0xede3ff),in:.rect(cornerRadius:35))
            Picker("View",selection:$audience) {
                Text("Your view").tag(0)
                Text("Their view").tag(1)
            }.pickerStyle(.segmented).accessibilityIdentifier("partner-views")
            Text("Alex and Robin are fictional. No contact is invited.")
                .font(.footnote).multilineTextAlignment(.center)
        }
        .padding(.horizontal,24).padding(.vertical,34)
        .frame(maxWidth:.infinity)
        .foregroundStyle(Color(rose:0x1f1a2b))
        .background(LinearGradient(colors:[Color(rose:0xf4efff),Color(rose:0xfbfaff)],startPoint:.top,endPoint:.bottom))
        .environment(\.colorScheme,.light)
    }
    private var welcome:some View {
        VStack(spacing:15) {
            if scheme == .dark {
                nightWelcome
            } else {
                ZStack(alignment:.leading) {
                    LinearGradient(colors:[Color(rose:0xe5d7ff),Color(rose:0xffe3ce)],startPoint:.topLeading,endPoint:.bottomTrailing)
                    Bloom(shade:Color(rose:0xa481e2),petals:6).frame(width:178).offset(x:-52,y:-146)
                    HStack(spacing:0) {
                        VStack(alignment:.leading,spacing:15) {
                            Text("OpenFlo\nfor Partners").floHeading(32)
                            Text("Explore the local preview").font(.callout.weight(.medium))
                            ForEach(["Choose what appears","Try a pairing code","Stay in control"],id:\.self){
                                Label($0,systemImage:"checkmark").font(.system(size:13,weight:.semibold))
                            }
                        }.frame(maxWidth:.infinity,alignment:.leading)
                        ZStack {
                            RoundedRectangle(cornerRadius:90).fill(Color(rose:0xe19d89)).rotationEffect(.degrees(23))
                            AliasMark(index:2,size:95).offset(x:-23,y:36)
                            AliasMark(index:0,size:102).offset(x:11,y:-37)
                        }.frame(width:124,height:220)
                    }.foregroundStyle(Color(rose:0x251c35)).padding(.horizontal,17)
                }.frame(height:290).clipped()
            }
            VStack(spacing:14) {
                if scheme == .light {
                    JournalCard {
                        Text("What your partner sees").floHeading(20)
                        Picker("View",selection:$audience) {
                            Text("Your view").tag(0)
                            Text("Their view").tag(1)
                        }.pickerStyle(.segmented).accessibilityIdentifier("partner-views")
                        ZStack {
                            mock(false).rotationEffect(.degrees(-6)).offset(x:-59,y:18).zIndex(audience==0 ? 1:0)
                            mock(true).rotationEffect(.degrees(6)).offset(x:59,y:-10).zIndex(audience==1 ? 1:0)
                        }.frame(maxWidth:.infinity,minHeight:280).clipped()
                        Text("Alex and Robin are fictional. No contact is invited and your own journal is never shown.")
                            .font(.footnote).foregroundStyle(.secondary)
                    }.padding(.top,-31)
                }
                JournalCard {
                    Text("Explore OpenFlo for Partners").font(.headline)
                    ReadingRail(ids:["privacy","cycle","method","diary"]){article = .article($0)}
                }
                JournalCard {
                    Text("Popular questions answered").font(.headline)
                    faq(0,"What is this preview?","You can try pairing two examples and see each view. There is no remote account or delivery service.")
                    faq(1,"How can I try linking?","Generate a code, prepare a pretend invitation, then accept it from Robin’s example profile on this device.")
                    faq(2,"What information will be shared?","Choose which example fields are visible. Your private entries, comments, notes, profile and test results are always excluded.")
                    faq(3,"Can I stop sharing at any time?","Yes. Choose Stop sharing, review the two confirmation screens and confirm. The previous example code will stop working.")
                }
                JournalCard(color:Color.lavender.opacity(0.2)) {
                    Text("Ways to feel supported").floHeading(21)
                    Text("“When I ask for a quiet evening, a short walk together is enough.”").font(.title3.bold()).padding(.vertical,18)
                    Text("Alex · Example conversation").font(.footnote)
                }
                JournalCard(color:Color(rose:0xdaed74)) {
                    Text("Connect in two easy steps").floHeading(22)
                    Label("1. Invite the other example profile with a temporary code.",systemImage:"envelope.fill")
                    Divider()
                    Label("2. Accept the invitation from the second example.",systemImage:"person.2.fill")
                }.foregroundStyle(.black)
                JournalCard {
                    Text("Insights for both of you").floHeading(21)
                    ReadingRail(ids:["cycle","visit","privacy","rest"]){article = .article($0)}
                }
                JournalCard {
                    Text("More questions answered").font(.headline)
                    faq(4,"Can a partner edit my data?","No. This walkthrough has no access to private journal records.")
                    faq(5,"Can a partner send messages?","No. This preview never contacts other people.")
                    faq(6,"What happens if my code expires?","Close the old invitation and generate a fresh one. The earlier code and link are no longer accepted.")
                }
            }.padding(.horizontal,15)
        }
    }
    private func faq(_ n:Int,_ title:String,_ body:String)->some View {
        VStack {
            Divider()
            DisclosureGroup(isExpanded:Binding(get:{question==n},set:{question=$0 ? n:nil})){
                Text(body).font(.callout).lineSpacing(4).padding(.vertical,10)
            } label:{Text(title).font(.callout.weight(.medium)).padding(.vertical,6)}.tint(.primary)
                .accessibilityIdentifier("partner-faq-\(n)")
        }
    }
    private func mock(_ second:Bool)->some View {
        VStack(spacing:10) {
            Text(second ? "Robin’s view":"Alex’s view").font(.caption2.bold()).padding(7).background(.white,in:.capsule)
            HStack {ForEach(1...7,id:\.self) {i in Text("\(i)").font(.system(size:9)).bold()}}
            Text(second ? "Alex’s day":"Period").font(.caption)
            Text("Day 1").floHeading(22)
            if second {Text("Example preview").font(.caption2)}
            else { HStack {ForEach(0..<3,id:\.self){_ in Circle().fill(.white.opacity(0.8)).frame(width:27,height:27)}} }
            HStack(spacing:4){ForEach(0..<3,id:\.self){n in JournalCover(item:JournalLesson.all[n]).frame(width:37,height:50).clipShape(.rect(cornerRadius:6))}}
        }.padding(10).frame(width:157,height:230).foregroundStyle(.black)
            .background(LinearGradient(colors:[.white,second ? Color(rose:0xc2e8e2):Color(rose:0xffcedd)],startPoint:.top,endPoint:.bottom),in:.rect(cornerRadius:23))
            .overlay(RoundedRectangle(cornerRadius:23).stroke(.white,lineWidth:4))
            .shadow(color:.black.opacity(0.14),radius:12,y:3)
    }
    private var connected:some View {
        VStack(spacing:16) {
            Text("Partner").font(.headline)
            title.padding(.vertical,17)
            Text("You’re always in control").floHeading(23)
            Text("Robin can only view the example data you select below. You can revoke access to this preview at any time.")
                .font(.callout).multilineTextAlignment(.center)
            Button("Stop sharing"){end=true}.frame(maxWidth:.infinity,minHeight:47).foregroundStyle(.primary)
                .background(Color.quiet,in:.capsule).accessibilityIdentifier("partner-stop")
            Text("What your partner can see").floHeading(22).padding(.top,19)
            JournalCard {
                ForEach(["Cycle day","Reminders"],id:\.self){name in
                    Toggle(name,isOn:Binding(get:{journal.prefs.partnerTopics.contains(name)},set:{new in
                        if new {journal.book.profile.partnerTopics.insert(name)}
                        else {journal.book.profile.partnerTopics.remove(name)}
                    })).accessibilityIdentifier("share-"+name)
                }
            }
            JournalCard(alignment:.center) {
                Text("Robin’s example view").font(.headline)
                AliasMark(index:2,size:70)
                if preview.isEmpty { Text("No example fields selected") }
                ForEach(preview,id:\.self){name in
                    Text(name).floHeading(24).foregroundStyle(.white).padding(.vertical,25).frame(maxWidth:.infinity)
                        .background(Color.rose,in:.rect(cornerRadius:12))
                }
                Text("Data shown for Alex only").font(.caption).foregroundStyle(.secondary)
            }
            JournalCard {
                Text("Learn together").floHeading(20)
                ReadingRail(ids:["cycle","method","diary","visit"]){article = .article($0)}
                Text("Talk about what feels helpful").font(.headline)
                Text("Which small things make a difference when a day gets busy?")
            }
            if journal.prefs.partnerTopics.contains("Reminders") {
                JournalCard {
                    Label("Example notification",systemImage:"bell.fill").font(.headline)
                    Text("A day on Alex’s calendar is coming up.")
                    Text("This is a preview. No notification has been scheduled.").font(.footnote).foregroundStyle(.secondary)
                }
            }
            Button("Privacy and support"){article = .article("privacy")}
        }.padding(16)
    }
}

struct InvitationPage:View {
    @EnvironmentObject private var journal:Journal
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var phase
    @State private var new=false
    @State private var retry=0
    @State private var example=false
    @State private var cancel=false
    private var invite:ExampleInvite? {journal.prefs.exampleInvite}
    private func refresh() {
        if var current=invite {
            let before=current.phase
            current.refresh(at:.now)
            if current.phase != before {journal.book.profile.exampleInvite=current}
        }
    }
    private func generate() {
        journal.book.profile.exampleInvite=nil
        retry+=1
    }
    var body:some View {
        VStack(spacing:15) {
            FlowHeader(title:"Partner")
            if let invite,invite.phase == .pending {
                AliasMark(index:2,size:89)
                Text("Waiting for Robin to pair").floHeading(23)
                VStack(alignment:.leading,spacing:16) {
                    Label("You’ve invited the example profile.",systemImage:"checkmark.circle.fill")
                    Label("Robin needs to confirm the code.",systemImage:"2.circle")
                    Label("Then you can view the two examples.",systemImage:"3.circle")
                }.font(.subheadline)
            } else {
                Text("OpenFlo for Partners").floHeading(30)
                    .foregroundStyle(LinearGradient(colors:[.orange,Color.rose,Color.lavender],startPoint:.leading,endPoint:.trailing))
                Text("Your example pairing code").font(.headline)
                Text("Use this one-time code in the other fictional profile. It expires in 15 minutes. Nothing leaves your phone.")
                    .font(.callout).multilineTextAlignment(.center)
            }
            if let invite {
                if invite.phase == .expired {
                    Text("This code expired").font(.title3.bold()).accessibilityIdentifier("expired-code")
                    FloAction("Generate another code",id:"new-code",action:generate)
                } else {
                    Text(journal.testing ? "••••••":invite.code).font(.system(size:31,weight:.bold,design:.monospaced)).tracking(2)
                        .frame(maxWidth:.infinity,minHeight:64).background(Color.quiet,in:.rect(cornerRadius:10)).accessibilityIdentifier("pair-code")
                    if invite.phase == .ready {
                        FloAction("Invite example partner",id:"partner-invite",compact:true) {
                            journal.book.profile.exampleInvite?.invite(at:.now)
                        }
                    } else if invite.phase == .pending {
                        FloAction("Open Robin’s profile",id:"partner-accept"){example=true}
                        Button("Replace invitation",action:generate)
                    }
                    Button("Preview expiry") {
                        journal.book.profile.exampleInvite?.expires=Date.distantPast
                        refresh()
                    }.font(.footnote).accessibilityIdentifier("expire-invite")
                }
            } else {
                ProgressView().frame(minHeight:67).accessibilityIdentifier("creating-invite")
                FloAction("Invite example partner",enabled:false,compact:true){}
            }
            Spacer()
            Text("Only the example pair can use this code. Your journal is private.")
                .font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.center)
            Button("Cancel invite"){cancel=true}.padding(.vertical,14).foregroundStyle(.secondary).accessibilityIdentifier("partner-cancel")
        }.padding(.horizontal,16)
            .task(id:retry) {
                if invite==nil {
                    do {try await Task.sleep(for:.milliseconds(journal.testing ? 2100:900))}catch{return}
                    guard invite==nil else{return}
                    journal.book.profile.exampleInvite=ExampleInvite()
                }
                refresh()
                if let invite,invite.expires.timeIntervalSinceNow>0 {
                    do {try await Task.sleep(for:.seconds(invite.expires.timeIntervalSinceNow));refresh()} catch {}
                }
            }
            .onChange(of:phase){_,value in if value == .active {refresh()}}
            .sheet(isPresented:$example,onDismiss:{if journal.prefs.exampleInvite?.phase == .linked {dismiss()}}) {
                if let token=invite?.id { PartnerAcceptance(token:token) }
            }
            .alert("Cancel this invitation?",isPresented:$cancel){
                Button("Cancel invite",role:.destructive){journal.book.profile.exampleInvite=nil;dismiss()}
                Button("Keep invitation",role:.cancel){}
            }
    }
}

struct PartnerAcceptance:View {
    @EnvironmentObject private var journal:Journal
    @Environment(\.dismiss) private var dismiss
    let token:UUID
    @State private var input=""
    @State private var problem=false
    var body:some View {
        VStack(spacing:19) {
            FlowHeader(title:"Robin’s profile")
            AliasMark(index:2,size:88)
            Text("Accept Alex’s invitation?").floHeading(23)
            Text("Only Alex’s selected example fields will be visible here.").multilineTextAlignment(.center)
            SecureField("Pairing code",text:$input).textInputAutocapitalization(.characters).autocorrectionDisabled()
                .multilineTextAlignment(.center).font(.title2.monospaced()).padding().background(Color.quiet,in:.rect(cornerRadius:13))
                .accessibilityIdentifier("enter-code")
            Button("Use example code"){input=journal.prefs.exampleInvite?.code ?? ""}.accessibilityIdentifier("fill-code")
            if problem {Text("Check your code or request a new invitation.").foregroundStyle(Color.raspberry)}
            Spacer()
            FloAction("Accept invitation",id:"accept-invite",enabled:input.count==6) {
                guard var pair=journal.prefs.exampleInvite else{return}
                if pair.pair(token:token,typed:input.uppercased(),now:.now) {
                    journal.book.profile.exampleInvite=pair
                    dismiss()
                } else {problem=true}
            }
        }.padding()
    }
}

struct EndPairing:View {
    @EnvironmentObject private var journal:Journal
    @Environment(\.dismiss) private var dismiss
    @State private var stage=0
    var body:some View {
        VStack(alignment:.leading,spacing:27) {
            if stage<2 {
                CloseFlo()
                ScrollView {
                    VStack(alignment:.leading,spacing:22) {
                        Text(stage==0 ? "What will happen when I stop sharing?":"What next for your partner?").floHeading(26)
                        Text(stage==0 ? "Robin will lose access to":"The other profile loses").bold()
                        Label("The example cycle card",systemImage:"xmark.circle.fill").foregroundStyle(Color.raspberry)
                        Label("Any example notification previews",systemImage:"xmark.circle.fill").foregroundStyle(Color.raspberry)
                        Text("Your journal and settings stay on your device. You can create a new invitation later.")
                        if stage==0 {
                            Text("What happens to the invitation?").font(.headline)
                            Text("The code is discarded when you confirm. To start over, open Partner and ask for a new code. The other example profile must accept that invitation.")
                            Text("Do I need to cancel a payment?").font(.headline)
                            Text("This pairing is a local demonstration. It has no subscription or payment. No real account will change.")
                            Text("Your previous reports").font(.headline)
                            Text("Stopping the example cannot recall a separate file you shared. Check your chosen destination to manage copies.")
                        }
                    }.lineSpacing(5).frame(maxWidth:.infinity,alignment:.leading)
                }.id(stage)
                FloAction(stage==0 ? "Continue":"Yes, stop sharing",id:"stop-step-\(stage)",color:.night){
                    if stage==0 {stage=1} else {
                        journal.book.profile.exampleInvite=nil
                        journal.book.profile.showExamplePartner=false
                        stage=2
                    }
                }
                Button("I want to keep sharing"){dismiss()}.frame(maxWidth:.infinity).accessibilityIdentifier("keep-sharing")
            } else {
                Spacer()
                Text(stage==2 ? "Cancelling example access":"You’ve stopped sharing").floHeading(26).frame(maxWidth:.infinity)
                    .multilineTextAlignment(.center)
                if stage==2 {
                    ProgressView().frame(maxWidth:.infinity).accessibilityIdentifier("stopping").task{
                        do {try await Task.sleep(for:.seconds(journal.testing ? 2.1:1));if journal.prefs.exampleInvite==nil {stage=3}}catch{}
                    }
                } else {Text("The old code can’t be used again.").frame(maxWidth:.infinity)}
                Spacer()
                if stage==3 {FloAction("Got it",id:"stop-complete"){dismiss()}}
            }
        }.padding(19).interactiveDismissDisabled(stage==2)
    }
}
