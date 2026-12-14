import SwiftUI

enum StartPage:Int,CaseIterable {
    case splash=1,hello,mission,consent,name,greeting,who,year,quote,interests
    case energy,signals,ready,reasons,patterns,attitude,example,quotes,journey,history,date,summary,analysis,symptoms
    case partner,height,night,sleep,rest,customizing,comparison,pledge,plan,account
    var index:Double {Double(rawValue)/Double(Self.allCases.count)}
    var optional:Bool {[.name,.year,.interests,.reasons,.attitude,.history,.date,.symptoms,.partner,.height,.sleep].contains(self)}
    var illustrated:Bool {[.energy,.signals,.ready,.patterns,.example,.quotes,.journey,.summary,.height,.night,.sleep,.rest,.pledge].contains(self)}
    var hideAction:Bool {[.splash,.hello,.mission,.greeting,.who,.history,.date,.partner,.sleep,.pledge,.plan,.account].contains(self)}
    var hidesBar:Bool {[.splash,.hello,.mission,.plan,.account].contains(self)}
    var footerLabel:String {
        switch self {
        case .name:"Continue"
        case .ready:"I’m ready"
        case .symptoms:"Apply choices"
        case .comparison:"Let’s do this!"
        default:"Next"
        }
    }
}

struct SetupJourney:View {
    @EnvironmentObject var journal:Journal
    @Environment(\.accessibilityReduceMotion) var reduce
    @State var page=StartPage.splash
    @State var answered=Set<Int>()
    @State var profile=JournalPreferences()
    @State var selected=Set<Int>()
    @State var symptoms=Set<String>()
    @State var none=false
    @State var invite=false
    @State var replay=false
    @State var legal=false
    @State var pair=false
    @State var note=false
    @State var monthOffset=0
    @State var reviewing=false
    @State var progress=0.12
    @State var seal=false
    @State var expanding=false
    @State var code=""
    @State var sampleNotice=false
    @State var healthDetails=false
    @State var previous:[StartPage]=[]
    @FocusState var enteringName:Bool
    private var canAdvance:Bool {
        switch page {
        case .consent:answered.isSuperset(of:[0,1])
        case .name: !profile.name.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty
        case .year:profile.year != nil
        case .interests: !profile.features.isEmpty
        case .reasons: !profile.reasons.isEmpty
        case .attitude: !profile.relationship.isEmpty
        case .symptoms:none || !symptoms.isEmpty
        default:true
        }
    }
    func go(_ target:StartPage) {
        enteringName=false
        previous.append(page)
        page=target
    }
    func advance(){
        if page == .name {profile.name=String(profile.name.trimmingCharacters(in:.whitespacesAndNewlines).prefix(40))}
        if page == .height && profile.height==nil {profile.height=62}
        if let next=StartPage(rawValue:page.rawValue+1){go(next)}
    }
    func skip(){
        switch page {
        case .name:profile.name="";go(.who)
        case .year:profile.year=nil;advance()
        case .interests:profile.features.removeAll();profile.goal = .cycle;advance()
        case .reasons:profile.reasons.removeAll();advance()
        case .attitude:profile.relationship="";advance()
        case .history,.date:selected=[];reviewing=false;go(.symptoms)
        case .symptoms:symptoms=[];none=false;advance()
        case .height:profile.height=nil;advance()
        case .sleep:profile.sleepTarget=nil;go(.customizing)
        case .partner:profile.exampleInvite=nil;advance()
        default:advance()
        }
    }
    private func back(){
        enteringName=false
        if page == .date && reviewing {reviewing=false;selected=[];return}
        if let old=previous.popLast() {page=old}
    }
    func commit(_ registered:Bool) {
        guard !journal.hasData else{return}
        var created=CycleBook()
        created.profile=profile
        created.profile.exampleAccount=registered ? "sam@example.invalid":nil
        created.profile.goals["guide"]=answered.contains(2) ? "show":"hide"
        created.periods=selected.filter{$0<=journal.today.ordinal}
        if !symptoms.isEmpty {
            var entry=DayEntry()
            entry.tags=symptoms
            created.set(entry,on:journal.today)
        }
        created.ready=true
        journal.book=created
        journal.selected=journal.today
    }
    private func tapIntro() {
        switch page {
        case .splash,.hello,.mission,.greeting:advance()
        default:break
        }
    }
    private var spotlight:Bool { [.splash,.hello,.mission].contains(page) }
    var body:some View {
        ZStack {
            backdrop
            VStack(spacing:0) {
                if !page.hidesBar {
                    header.foregroundStyle([.night,.sleep,.rest].contains(page) ? Color.white:Color.primary)
                }
                if page == .plan {
                    PlanPreview { choice in profile.planName=choice;advance() }
                } else if page == .account {
                    AccountChoice {registered in commit(registered)}
                } else if spotlight {
                    intro
                } else if page == .pledge {
                    pledge
                } else {
                    GeometryReader { proxy in
                        ScrollView {
                            VStack(spacing:18) {
                                content
                            }.frame(maxWidth:.infinity)
                                .frame(minHeight:proxy.size.height-14,alignment:contentAlignment)
                                .padding(.horizontal,page == .rest ? 0 : (page == .date ? 5 : 18)).padding(.vertical,page == .rest ? 0 : 7)
                        }.scrollDismissesKeyboard(.immediately)
                    }.id(page.rawValue)
                    if !page.hideAction {
                        FloAction(page.footerLabel,id:"setup-next",enabled:canAdvance,compact:![.consent,.year,.height].contains(page),action:advance)
                            .padding(.horizontal,page == .consent ? 64:18).padding(.vertical,11)
                    }
                }
            }
            if expanding {
                Circle().fill(Color.rose).scaleEffect(seal ? 4.6:0.1).ignoresSafeArea().accessibilityHidden(true)
                ChargeGraphic(value:93,size:141).opacity(seal ? 1:0)
            }
        }
        .animation(reduce ? nil:.easeInOut(duration:0.22),value:page)
        .task(id:page) {
            let start=page
            progress=0.12
            if [.splash,.hello,.mission,.greeting].contains(start) && !journal.testing && !UIAccessibility.isVoiceOverRunning {
                try? await Task.sleep(for:.seconds(start == .splash ? 1.0:2.3))
                if !Task.isCancelled && start==page {tapIntro()}
            } else if page == .customizing {
                try? await Task.sleep(for:.seconds(0.5))
                if !Task.isCancelled {withAnimation(reduce ? nil:.easeOut(duration:1.9)){progress=1}}
            }
        }
        .sheet(isPresented:$invite){
            SetupInvite(current:$profile.exampleInvite){invite=false;advance()}
        }
        .sheet(isPresented:$pair){SetupPairCode{pair=false;go(.year)}}
        .sheet(isPresented:$legal){NavigationStack{PrivacyAnswers().toolbar{ToolbarItem(placement:.cancellationAction){CloseFlo()}}}}
        .sheet(isPresented:$replay){ExampleSignIn(registering:false){replay=false;journal.showExamples(periodToday:true)}}
        .alert("Use an example journal?",isPresented:$sampleNotice) {
            Button("Open example"){journal.showExamples()}
            Button("Cancel",role:.cancel){}
        }message:{Text("This fills the journal with fictional entries. You can erase them in Settings to start again.")}
        .alert("What can Health share?",isPresented:$healthDetails) {
            Button("OK",role:.cancel){}
        }message:{Text("The journal supports an optional review of today’s steps after setup. For period history, enter only days you remember or skip this step.")}
    }
    private var contentAlignment:Alignment {
        if [.consent,.interests,.reasons,.attitude,.date,.height,.partner,.symptoms,.account,.example,.summary,.sleep,.rest].contains(page){return .top}
        return .center
    }
    private var header:some View {
        VStack(spacing:8) {
            ZStack {
                FloWordmark()
                HStack {
                    if page != .consent {
                        CircleButton("chevron.left","Back",id:"setup-back",action:back)
                    }
                    Spacer()
                    if page == .interests {
                        Button("Log in"){replay=true}.font(.callout).frame(minHeight:40).accessibilityIdentifier("setup-login")
                        Button("Skip",action:skip).font(.callout).foregroundStyle(.secondary).frame(minHeight:40).accessibilityIdentifier("setup-skip")
                    } else if page.optional {
                        Button("Skip",action:skip).font(.callout).foregroundStyle(.secondary).frame(minHeight:40).accessibilityIdentifier("setup-skip")
                    } else if page == .consent {
                        Button("Log in"){replay=true}.font(.callout).frame(minHeight:40).accessibilityIdentifier("setup-login")
                    }
                }
            }.frame(height:42)
            if page != .rest && page.rawValue>=StartPage.reasons.rawValue && page.rawValue<StartPage.pledge.rawValue {
                ProgressView(value:(page.index-0.32)/0.68).tint(Color.rose).padding(.horizontal,45)
            }
        }.padding(.horizontal,12)
    }
    @ViewBuilder private var backdrop:some View {
        if page == .splash {
            LinearGradient(colors:[Color(rose:0xe47f88),Color(rose:0xd95e85)],startPoint:.topTrailing,endPoint:.bottomLeading).ignoresSafeArea()
        } else if [.hello,.mission].contains(page) {
            Garden()
        } else if page.illustrated {
            if page == .rest {
                Color.raisedPaper.ignoresSafeArea()
                VStack(spacing: 0) {
                    Color.night.frame(height: 42).ignoresSafeArea(edges: .top)
                    Spacer()
                }
            } else if [.night,.sleep].contains(page) {
                Color.night.ignoresSafeArea()
                SkyArt(night:true).ignoresSafeArea()
            } else {
                LinearGradient(colors:[Color.rose.opacity(0.12),Color.lavender.opacity(0.09),Color.raisedPaper],startPoint:.top,endPoint:.bottom).ignoresSafeArea()
                if [.energy,.signals,.ready,.patterns].contains(page){SkyArt(night:false).ignoresSafeArea()}
            }
        } else {Color.paper.ignoresSafeArea()}
    }
    private var intro:some View {
        Button(action:tapIntro){
            ZStack {
                if page == .splash {
                    VStack(spacing:2) {
                        PetalMark().fill(.white,style:FillStyle(eoFill:true)).frame(width:158,height:180).rotationEffect(.degrees(22))
                        Text("Flo").font(.system(size:72,weight:.heavy,design:.serif)).italic().foregroundStyle(.white)
                    }.shadow(color:.black.opacity(0.08),radius:3,y:3)
                } else {
                    VStack {
                        FloWordmark()
                        Spacer()
                        if page == .hello {Text("Hello,\nI’m OpenFlo").floHeading(38)}
                        else {
                            Text("Your own space\nfor every cycle").floHeading(32)
                            Text("Get to know your patterns, one day at a time.").font(.footnote).foregroundStyle(.secondary).padding(.top,5)
                        }
                        Spacer()
                    }.multilineTextAlignment(.center).foregroundStyle(.black).padding(.horizontal,13)
                }
            }.frame(maxWidth:.infinity,maxHeight:.infinity).contentShape(.rect)
        }.buttonStyle(.plain).accessibilityIdentifier("intro-"+String(page.rawValue)).accessibilityHint("Next")
    }
    @ViewBuilder private var content:some View {
        switch page {
        case .consent:choices
        case .name:nameEntry
        case .greeting:
            Button(action:advance) {
                VStack(spacing:21) {
                    PetalMark().fill(Color.rose).frame(width:58,height:58).rotationEffect(.degrees(20))
                    Text("Nice to meet you, \(profile.nickname)!").floHeading(26)
                }.frame(maxWidth:.infinity,minHeight:260).contentShape(.rect)
            }.buttonStyle(.plain).accessibilityIdentifier("greeting")
        case .who:
            heading("Are you using OpenFlo for yourself?")
            VStack(spacing:8){
                wide("Yes",id:"setup-self",action:advance)
                wide("No, I have a partner code",id:"setup-partner-code"){pair=true}
            }
        case .year:yearEntry
        case .quote:quotation
        case .interests:interests
        case .energy,.signals,.ready,.patterns:charge
        case .reasons,.attitude:questions
        case .example,.quotes,.journey:showcase
        case .history:history
        case .date:dateForm
        case .summary,.analysis:reading
        case .symptoms:symptomSelection
        case .partner:partnerCard
        case .height:heightEntry
        case .night,.sleep,.rest:sleepQuestions
        case .customizing,.comparison:recap
        default:EmptyView()
        }
    }
    func heading(_ text:String)->some View {
        Text(text).floHeading(24).multilineTextAlignment(.center).fixedSize(horizontal:false,vertical:true)
    }
    func wide(_ label:String,id:String,action:@escaping ()->Void)->some View {
        Button(action:action) {
            Text(label).font(.callout.weight(.medium)).padding(15).frame(maxWidth:.infinity,minHeight:61,alignment:.leading)
                .background(Color.quiet,in:.rect(cornerRadius:7))
        }.buttonStyle(.plain).accessibilityIdentifier(id)
    }
}
