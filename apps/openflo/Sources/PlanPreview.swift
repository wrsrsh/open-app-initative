import SwiftUI

struct PlanPreview:View {
    enum Page:String {
        case choose,pending,failed,success,gift,offer,ready,tour,reminder,extra,learn
    }
    let finish:(String?)->Void
    @Environment(\.dismiss) private var dismiss
    @State private var page=Page.choose
    @State private var plan=1
    @State private var expanded=false
    @State private var trialReminder=false
    @State private var showAlternate=false
    @State private var reminderSaved=false
    @State private var restored=false
    @State private var inFlight=false
    @Environment(\.accessibilityReduceMotion) private var reduce
    private let options=["14-Day Free Trial","Yearly Plan","Family Plan","Monthly"]
    private let amounts=["$0 today · example","$64.98 / yr","$64.98 / yr","$12.98 / mo"]
    private var choice:String {
        if showAlternate {return "Gift offer · preview"}
        if plan==0 && reminderSaved {return "Trial & reminder preview"}
        return "\(options[plan]) · preview"
    }
    private var vibrant:Bool {page == .success}
    var body:some View {
        ZStack {
            if vibrant {
                LinearGradient(colors:[Color.lavender,.pink,Color.raspberry],startPoint:.topTrailing,endPoint:.bottomLeading).ignoresSafeArea()
            } else if page == .ready || page == .tour || page == .reminder {
                LinearGradient(colors:[Color.rose.opacity(0.14),Color.raisedPaper],startPoint:.topLeading,endPoint:.bottomTrailing).ignoresSafeArea()
            }
            VStack(spacing:0) {
                ZStack {
                    HStack {
                        if page != .pending {
                            CircleButton("xmark","Close preview",id:"plan-close"){finish(nil)}
                        }
                        Spacer()
                        if page == .choose {Button("Restore"){restored=true}.font(.caption).foregroundStyle(.secondary)}
                    }
                    if !vibrant {FloWordmark()}
                }.frame(height:44).padding(.horizontal,10)
                Text("PREVIEW  ·  No purchases or charges").font(.caption2.weight(.semibold)).foregroundStyle(vibrant ? Color.white:Color.secondary)
                if page == .choose {
                    chooser
                } else if page == .pending || page == .failed {
                    transaction
                } else {
                    GeometryReader { proxy in
                        ScrollView {
                            VStack(spacing:21) {
                                Spacer(minLength:15)
                                presentation
                                Spacer(minLength:15)
                            }.frame(maxWidth:.infinity).frame(minHeight:proxy.size.height-10).padding(.horizontal,22)
                        }
                    }.id(page.rawValue)
                    FloAction(nextTitle,id:"plan-next",color:vibrant ? .black:Color.raspberry){advance()}.padding(.horizontal,22).padding(.bottom,8)
                }
            }
            if expanded {
                Color.black.opacity(0.53).ignoresSafeArea().onTapGesture{expanded=false}
                VStack {
                    Spacer()
                    VStack(spacing:10) {
                        ForEach(0..<4,id:\.self) {n in
                            if n==0 || n==1 {Text(n==0 ? "14-Day Free Trial":"No free trial").font(.headline).frame(maxWidth:.infinity,alignment:.leading)}
                            option(n,list:true)
                        }
                        purchase
                        Button("Go back"){expanded=false}.foregroundStyle(.primary).bold().frame(minHeight:41).accessibilityIdentifier("plan-back")
                    }.padding(16).background(Color.raisedPaper,in:.rect(topLeadingRadius:23,topTrailingRadius:23)).transition(.move(edge:.bottom))
                }.ignoresSafeArea(.container,edges:.bottom).accessibilityAddTraits(.isModal)
            }
        }.animation(reduce ? nil:.easeInOut(duration:0.28),value:expanded)
        .animation(reduce ? nil:.easeInOut(duration:0.2),value:page)
        .alert("Example plan",isPresented:$restored){Button("OK",role:.cancel){}}message:{Text("There are no purchases to restore. This example never opens a payment sheet.")}
    }
    private var chooser:some View {
        VStack(spacing:8) {
            ScrollView {
                VStack(spacing:15) {
                    Text("Choose your plan").floHeading(31).padding(.top,24)
                    Image(systemName:"star.fill").foregroundStyle(.orange).overlay{
                        HStack(spacing:7){ForEach(0..<5,id:\.self){_ in Image(systemName:"star.fill")}}.fixedSize().foregroundStyle(.orange)
                    }.padding(.top,6).accessibilityHidden(true)
                    Text("Explore your calendar, daily journal and short lessons together.").font(.callout).multilineTextAlignment(.center)
                    Bloom(shade:Color.lavender.opacity(0.6),petals:8).frame(width:76,height:76)
                    ForEach(0..<3,id:\.self) {n in option(n)}
                }.padding(.horizontal,17)
            }
            purchase.padding(.horizontal,20)
            Button("View all plans and trials"){expanded=true}.foregroundStyle(.primary).bold().frame(minHeight:40).accessibilityIdentifier("plan-list")
            Button("Continue with limited access"){finish(nil)}.font(.footnote.bold()).foregroundStyle(Color.raspberry).frame(minHeight:39).accessibilityIdentifier("plan-limited")
        }.accessibilityHidden(expanded)
    }
    private var purchase:some View {
        FloAction(plan==0 ? "Start 14-Day Free Trial":"Continue",id:"plan-continue"){
            expanded=false
            page = .pending
            inFlight=false
        }
    }
    private func option(_ i:Int,list:Bool=false)->some View {
        let selected=plan==i
        let popular=i==1 && !list
        return Button {plan=i} label:{
            VStack(spacing:0) {
                if popular {Text("MOST POPULAR").font(.caption2.bold()).foregroundStyle(.white).frame(maxWidth:.infinity).padding(4).background(Color.rose)}
                HStack {
                    VStack(alignment:.leading,spacing:5) {
                        Text(i==0 && !list ? "Not sure yet? Start a free trial":options[i]).font(.system(size:i==0 ? 15:18,weight:.bold))
                        Text(amounts[i]).font(.caption)
                    }
                    Spacer()
                    if i==1 {Text("$5.41 / mo").font(.caption.weight(.medium))}
                    Image(systemName:selected ? "checkmark.circle.fill":"circle").foregroundStyle(selected ? Color.rose:.secondary)
                }.padding(.horizontal,12).padding(.vertical,10)
            }.background(selected ? Color.rose.opacity(0.09):Color.quiet,in:.rect(cornerRadius:8))
                .clipShape(.rect(cornerRadius:8))
                .overlay(RoundedRectangle(cornerRadius:8).stroke(selected ? Color.rose:Color.secondary.opacity(0.14),lineWidth:selected ? 2:1))
        }.buttonStyle(.plain).selectedTrait(selected).accessibilityIdentifier(list ? "offer-\(i)":"plan-\(i)")
    }
    private var transaction:some View {
        VStack(spacing:18) {
            Spacer()
            if page == .pending {
                ProgressView().scaleEffect(1.7)
                Text("Preview pending").floHeading(23)
                Text("Choose an example outcome. No transaction will be made.").multilineTextAlignment(.center)
                FloAction("Simulate approval",id:"plan-approve"){page = .success}
                Button("Simulate failure"){page = .failed}.accessibilityIdentifier("plan-fail")
            } else {
                SoftIcon(symbol:"exclamationmark",color:.rose,size:77)
                Text("The preview didn’t finish").floHeading()
                Text("No money was taken.").font(.callout)
                FloAction("Try again",id:"plan-retry"){page = .pending}
            }
            Button("Go back"){page = .choose}.bold().frame(minHeight:44).accessibilityIdentifier("plan-cancel")
            Spacer()
        }.padding(20)
    }
    @ViewBuilder private var presentation:some View {
        switch page {
        case .success:
            ZStack {
                ForEach(0..<18,id:\.self) { i in
                    RoundedRectangle(cornerRadius:2).fill(i%3==0 ? Color.white:Color.yellow).frame(width:5,height:16)
                        .rotationEffect(.degrees(Double(i*64))).offset(y:-134).rotationEffect(.degrees(Double(i*20)))
                }
                PetalMark().fill(.white,style:FillStyle(eoFill:true)).frame(width:140,height:146).rotationEffect(.degrees(20))
            }.frame(height:280)
            Text("Your plan preview\nis ready").floHeading(28).foregroundStyle(.white).multilineTextAlignment(.center)
        case .gift:
            Image(systemName:"gift.fill").font(.system(size:122)).symbolRenderingMode(.palette).foregroundStyle(.pink,.yellow)
            Text("A gift for you").floHeading(30)
            Text("Open the box to see the example offer.")
        case .offer:
            Text("Another way to try the plan").floHeading(33).multilineTextAlignment(.center)
            Text("46% OFF").floHeading(39).foregroundStyle(.white).padding(35).background(LinearGradient(colors:[Color.rose,.purple,.indigo],startPoint:.topLeading,endPoint:.bottomTrailing),in:.rect(cornerRadius:16))
            HStack {Text("$64.98").strikethrough(); Text("$34.98/year").bold()}
            Text("Example only. No renewal, payment or deadline.").font(.footnote).foregroundStyle(.secondary)
            Button("Keep my original selection"){page = .ready}.accessibilityIdentifier("plan-keep")
        case .ready:
            Garden().frame(height:250).clipShape(.circle).overlay {ChargeGraphic(value:91,size:127)}
            Text("You’re all set").floHeading(35)
            Text("Take a quick look around.")
        case .tour:
            VStack(spacing:13){
                ForEach([("How you feel","heart.fill"),("Symptom patterns","chart.bar.fill"),("Cycle trends","calendar")],id:\.0){row in
                    JournalCard {HStack { SoftIcon(symbol:row.1);Text(row.0).bold();Spacer() }}
                }
            }.padding(.vertical,16)
            Text("Get to know your patterns").floHeading(28).multilineTextAlignment(.center)
            Text("Compare your own observations over time.").multilineTextAlignment(.center)
        case .reminder:
            Image(systemName:"bell.badge.fill").font(.system(size:93)).foregroundStyle(Color.rose)
            Text("A reminder, if you’d like").floHeading(26)
            Toggle("Enable trial reminder",isOn:$trialReminder).tint(Color.rose).accessibilityIdentifier("plan-reminder")
            JournalCard(color:Color.lavender.opacity(0.11)) {
                Label("Today · Trial begins",systemImage:"calendar")
                if trialReminder {Label("Day 12 · Reminder preview",systemImage:"bell.fill")}
                Label("Day 14 · Preview ends",systemImage:"checkmark.circle")
            }
            Text("The preview sends no email and sets no alerts.").font(.footnote)
            Button("Skip"){finish(choice)}.accessibilityIdentifier("reminder-skip")
        case .extra:
            JournalCover(item:JournalLesson.get("plans")).frame(height:271).clipShape(.rect(cornerRadius:18))
            Text("Understanding intimacy").floHeading(26)
            Text("Explore the conversation cards in your library. They’re included here for free.").multilineTextAlignment(.center)
        case .learn:
            JournalCover(item:JournalLesson.get("privacy")).frame(height:245).clipShape(.rect(cornerRadius:18))
            Text("Your pace, your choices").floHeading(29)
            Text("Save the subjects you want to return to.").multilineTextAlignment(.center)
        default: EmptyView()
        }
    }
    private var nextTitle:String {
        switch page {
        case .success:"Let’s go"
        case .gift:"Open now"
        case .ready:"Show me"
        case .tour:"Get started"
        case .reminder:trialReminder ? "Preview reminder":"Continue without a reminder"
        default:"Continue"
        }
    }
    private func advance(){
        switch page {
        case .success:page = .gift
        case .gift:page = .offer
        case .offer:showAlternate=true;page = .ready
        case .ready:page = .tour
        case .tour:page = plan==0 ? .reminder:.extra
        case .reminder:reminderSaved=trialReminder;page = .extra
        case .extra:page = .learn
        case .learn:finish(choice)
        default:break
        }
    }
}
