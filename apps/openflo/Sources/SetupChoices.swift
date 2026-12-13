import SwiftUI

struct SkyArt:View {
    let night:Bool
    @ViewBuilder var body:some View {
        GeometryReader {proxy in
            ZStack {
                if night {
                    ForEach(0..<27,id:\.self){i in
                        Image(systemName:"sparkle").foregroundStyle(.white.opacity(i.isMultiple(of:3) ? 0.8:0.48)).font(.system(size:CGFloat(7+(i%6)*3)))
                            .position(x:proxy.size.width*CGFloat((i*41+9)%100)/100,y:proxy.size.height*CGFloat((i*53+11)%93)/100)
                    }
                } else {
                    ForEach(0..<6,id:\.self){i in
                        Image(systemName:"cloud.fill").font(.system(size:CGFloat(32+(i*7)%35))).foregroundStyle(.white.opacity(0.9))
                            .position(x:proxy.size.width*CGFloat((i*43+7)%100)/100,y:proxy.size.height*CGFloat((i*15)%23+8)/100)
                    }
                    ForEach(0..<6,id:\.self){index in
                        RoundedRectangle(cornerRadius:24)
                            .fill(Color.rose.opacity(index%2==0 ? 0.055:0.091)).frame(width:85,height:CGFloat(120+index%3*39))
                            .position(x:CGFloat(index)*proxy.size.width*0.21,y:proxy.size.height*0.85)
                    }
                }
            }.clipped()
        }.allowsHitTesting(false).accessibilityHidden(true)
    }
}

extension SetupJourney {
    private var legalChoices:[String] {[
        "I agree to store my personal entries on this device so the app can show my journal, history and charts.",
        "I understand that the journal is for personal observations. Estimates are uncertain and must not be used as contraception.",
        "Show optional guided prompts based on the information I enter. This happens on this device. I can change my mind in Hide content at any time."
    ]}
    @ViewBuilder var choices:some View {
        ZStack {
            ForEach(0..<7,id:\.self){n in
                Image(systemName:"gearshape.fill").font(.system(size:CGFloat(31+n*8))).foregroundStyle(n%2==0 ? Color.orange.opacity(0.53):Color.secondary.opacity(0.2))
                    .offset(x:CGFloat(n%2==0 ? 1 : -1)*CGFloat(118-n*7),y:CGFloat(n-3)*26)
            }
            Image(systemName:"shield.fill").font(.system(size:139)).foregroundStyle(Color.rose.gradient)
                .overlay{PetalMark().fill(.white,style:FillStyle(eoFill:true)).frame(width:63,height:73).rotationEffect(.degrees(21))}
        }.frame(height:194).padding(.top,14).accessibilityHidden(true)
        heading("Your body. Your data.")
        Text("Your journal stays on this device. You decide what to record and what to share.").font(.callout).multilineTextAlignment(.center)
        VStack(alignment:.leading,spacing:12) {
            ForEach(0..<3,id:\.self){n in
                let selected=answered.contains(n)
                Button {
                    if selected {answered.remove(n)} else {answered.insert(n)}
                } label:{
                    HStack(alignment:.top,spacing:10) {
                        Image(systemName:selected ? "checkmark.circle.fill":"circle").font(.system(size:17)).foregroundStyle(selected ? Color.rose:Color.secondary)
                        VStack(alignment:.leading,spacing:5){
                            Text(legalChoices[n]).font(.system(size:14)).lineSpacing(3)
                            Text(n==2 ? "Optional":"Required").font(.caption2.bold()).foregroundStyle(.secondary)
                        }.fixedSize(horizontal:false,vertical:true)
                    }.frame(maxWidth:.infinity,alignment:.leading).contentShape(.rect)
                }.buttonStyle(.plain).selectedTrait(selected).accessibilityIdentifier("consent-\(n)")
            }
            Button("Read privacy & security"){legal=true}.font(.footnote).foregroundStyle(Color.raspberry).padding(.leading,27).accessibilityIdentifier("setup-policy")
        }.padding(.horizontal,8)
        Button(answered.count==3 ? "Clear all":"Accept all") {answered=answered.count==3 ? []:[0,1,2]}
            .font(.callout.bold()).frame(minHeight:38).accessibilityIdentifier("consent-all")
        Button("Explore a fictional journal"){sampleNotice=true}.font(.caption).foregroundStyle(.secondary).accessibilityIdentifier("setup-example")
    }
    @ViewBuilder var nameEntry:some View {
        Text("Let’s get to know each other!").font(.footnote)
        heading("What would you like OpenFlo to call you?")
        TextField("",text:$profile.name)
            .font(.system(size:29,weight:.bold)).multilineTextAlignment(.center)
            .textInputAutocapitalization(.words).autocorrectionDisabled().submitLabel(.continue)
            .padding(11).background(Color.quiet,in:.rect(cornerRadius:6)).focused($enteringName)
            .accessibilityLabel("Name").accessibilityIdentifier("setup-name")
            .onSubmit{if !profile.name.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty {advance()}}
    }
    @ViewBuilder var yearEntry:some View {
        heading("What year were you born?")
        Picker("Birth year",selection:$profile.year) {
            Text("Select").tag(nil as Int?)
            ForEach((journal.today.year-110)...journal.today.year,id:\.self){year in
                Text(String(year)).tag(Optional(year))
            }
        }.pickerStyle(.wheel).frame(height:234).padding(.top,49).accessibilityIdentifier("birth-year")
    }
    @ViewBuilder var quotation:some View {
        VStack(alignment:.leading,spacing:17) {
            Text("“\(Text("I can take my time").foregroundStyle(Color.rose)) and come back to what I wrote, even on days I don’t know how to explain it.”")
                .floHeading(31).fixedSize(horizontal:false,vertical:true)
            Text("An example journal reflection").font(.footnote).foregroundStyle(.secondary)
        }
        JournalCover(item:JournalLesson.get("privacy")).frame(height:272).clipShape(.rect(cornerRadius:26))
    }
    private var cards:[(String,String,Color)] {[
        ("Get pregnant","testtube.2",.rose),("Track pregnancy","figure.and.child.holdinghands",.orange),
        ("Track my period","calendar",.journalBlue),("Check my energy","battery.75percent",.green),
        ("Record my weight","scalemass.fill",.lagoon),("Explore intimacy","heart.fill",.rose),
        ("Track discharge","drop.fill",.lavender),("Explore contraception","pills.fill",.lagoon)
    ]}
    @ViewBuilder var interests:some View {
        heading("What can we help you do?").padding(.top,19)
        Text("Choose as many as you’d like.").font(.footnote).foregroundStyle(.secondary)
        LazyVGrid(columns:[GridItem(.flexible()),GridItem(.flexible())],spacing:11) {
            ForEach(cards.indices,id:\.self){ i in
                let item=cards[i]
                let active=profile.features.contains(item.0)
                Button {
                    if active {profile.features.remove(item.0)}
                    else {
                        if i==0 {profile.features.remove(cards[1].0)}
                        if i==1 {profile.features.remove(cards[0].0)}
                        profile.features.insert(item.0)
                    }
                    profile.goal=profile.features.contains(cards[1].0) ? .pregnancy:profile.features.contains(cards[0].0) ? .planning:.cycle
                } label:{
                    VStack(spacing:10) {
                        SoftIcon(symbol:item.1,color:item.2,size:54)
                        Text(item.0).font(.system(size:14,weight:.medium)).lineLimit(2).minimumScaleFactor(0.75)
                    }.frame(maxWidth:.infinity,minHeight:113).background(Color.raisedPaper,in:.rect(cornerRadius:12))
                        .shadow(color:.black.opacity(0.065),radius:5,y:4)
                        .overlay(RoundedRectangle(cornerRadius:12).stroke(active ? Color.rose:Color.clear,lineWidth:2))
                }.buttonStyle(.plain).selectedTrait(active).accessibilityIdentifier("interest-\(i)")
            }
        }
    }
    private var quoteText:String {
        switch page {
        case .energy:"Meet your Well-Being Battery. A place to check in with your energy."
        case .signals:"I’ll reflect what you log, so you can look back on how you felt."
        case .ready:"Ready to make a little space for yourself?"
        default:"Compare how you’re feeling with your sleep, activity and cycle."
        }
    }
    @ViewBuilder var charge:some View {
        Text(quoteText).font(.headline).multilineTextAlignment(.center).padding(19).frame(maxWidth:271)
            .background(Color.raisedPaper,in:.rect(cornerRadius:16))
        ZStack {
            if page == .ready {Bloom(shade:Color.orange.opacity(0.24),petals:11).frame(width:285,height:285)}
            ChargeGraphic(value:page == .energy ? 72:86,size:168).rotationEffect(.degrees(page == .signals ? -7:0))
            if page == .patterns {
                ForEach(0..<4,id:\.self){ i in
                    Label(["Cycle","Sleep","Symptoms","Activity"][i],systemImage:["drop","moon","heart","figure.walk"][i])
                        .font(.caption2.bold()).padding(9).background(Color.raisedPaper,in:.rect(cornerRadius:6))
                        .rotationEffect(.degrees(i%2==0 ? -9:9)).offset(x:i%2==0 ? -100:100,y:i<2 ? -92:94)
                }
            }
            if page == .signals {SoftIcon(symbol:"checkmark.seal.fill",color:.lagoon,size:58,solid:true).offset(x:105,y:-100)}
        }.frame(height:292)
    }
    private var reasons:[(String,String)] {[
        ("Knowing when my period is coming","Check the dates you logged and see a possible window for your next period."),
        ("Learning how my cycle varies","Compare lengths and make notes about what changed."),
        ("Understanding my cycle after birth control","Use a timeline to record changes and questions for your clinician."),
        ("Creating habits that work for me","Try tracking water, sleep and movement."),
        ("Learning about my symptoms","Review days together in your history."),
        ("Getting ready for a visit","Build a summary with the dates you choose.")
    ]}
    private var attitudes:[(String,String)] {[
        ("It’s a love-hate relationship 🙂","It’s okay to feel differently from one day to the next."),
        ("Embarrassed 😕","Write only what feels right. Your journal stays here."),
        ("I hate it 😤","Leave space for the things you find hard."),
        ("I want to understand it better 🧐","Compare entries and jot down questions as they come up."),
        ("We’ve become friends 🙂","Keep a record of what feels right.")
    ]}
    @ViewBuilder var questions:some View {
        let multi=page == .reasons
        let opts=multi ? reasons:attitudes
        ChargeGraphic(value:85,size:48)
        heading(multi ? "What are your main reasons for using OpenFlo?":"How do you feel about your period, \(profile.nickname)?")
        if multi {Text("Choose all that apply.").font(.footnote).foregroundStyle(.secondary)}
        VStack(spacing:8) {
            ForEach(opts.indices,id:\.self){i in
                let name=opts[i].0
                let active=multi ? profile.reasons.contains(name):profile.relationship==name
                Button {
                    if multi {
                        if active {profile.reasons.remove(name)} else {profile.reasons.insert(name)}
                    } else {profile.relationship=name}
                } label:{
                    VStack(alignment:.leading,spacing:8){
                        HStack {
                            Text(name).font(.system(size:15,weight:.medium)).fixedSize(horizontal:false,vertical:true)
                            Spacer()
                            if multi {Image(systemName:active ? "checkmark.circle.fill":"circle").font(.callout)}
                        }
                        if active {Text(opts[i].1).font(.footnote).fixedSize(horizontal:false,vertical:true)}
                    }.padding(15).frame(maxWidth:.infinity,minHeight:63,alignment:.leading)
                        .foregroundStyle(active ? Color.white:Color.primary)
                        .background(active ? Color.rose:Color.quiet,in:.rect(cornerRadius:8))
                }.buttonStyle(.plain).selectedTrait(active).accessibilityIdentifier((multi ? "reason-":"attitude-")+String(i))
            }
        }
    }
    @ViewBuilder var showcase:some View {
        if page == .example {
            ZStack {
                Circle().fill(.white.opacity(0.54)).frame(width:304)
                VStack(spacing:10) {
                    WeekLabels()
                    HStack(spacing:5){ForEach(0..<7,id:\.self){ n in Text("\(n+7)").font(.callout).frame(width:31,height:31).background(n==2 ? Color.rose.opacity(0.23):.clear,in:.circle) }}
                    Text("Period in").font(.footnote)
                    Text("3 days").floHeading(40)
                    Text("Example estimate").font(.caption)
                }.frame(width:265)
                SoftIcon(symbol:"heart.fill",size:68,solid:true).offset(x:103,y:109)
                SoftIcon(symbol:"drop.fill",color:.lavender,size:59,solid:true).offset(x:-108,y:-110)
            }.frame(height:326)
            heading("Notice a pattern over time")
            Text("Dates are estimates. Your history can help you understand what’s usual for you.").multilineTextAlignment(.center)
        } else if page == .quotes {
            JournalCard {Text("“I walked after breakfast today. By lunch I felt ready for the afternoon.”");Text("Example note · Morning").font(.caption).foregroundStyle(.secondary)}
            Bloom(shade:.rose,petals:9).frame(width:111,height:111)
            heading("A few words are enough")
            JournalCard {Text("“Last night was restless. I’ll see if an earlier bedtime feels different.”");Text("Example note · Evening").font(.caption).foregroundStyle(.secondary)}
        } else {
            JournalCard{heading("First, let’s look at your cycle")}
            ZStack {
                Wave().stroke(Color.orange.opacity(0.28),style:StrokeStyle(lineWidth:12,dash:[21,10])).rotationEffect(.degrees(55)).frame(width:257,height:165)
                ChargeGraphic(value:65,size:87).rotationEffect(.degrees(11)).offset(x:54,y:-95)
                SoftIcon(symbol:"calendar",size:61,solid:true).offset(x:-39,y:83)
                SoftIcon(symbol:"moon.fill",color:.lavender,size:46,solid:true).offset(x:107,y:139)
            }.frame(height:369)
        }
    }
}
