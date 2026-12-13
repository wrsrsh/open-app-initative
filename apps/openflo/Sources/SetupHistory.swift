import SwiftUI

extension SetupJourney {
    @ViewBuilder var history:some View {
        JournalCard {
            WeekLabels()
            LazyVGrid(columns:Array(repeating:GridItem(.flexible()),count:7),spacing:13) {
                ForEach(0..<35,id:\.self){ i in
                    if i>=22 && i<=26 { Image(systemName:"drop.fill").foregroundStyle(Color.rose).frame(height:21) }
                    else {Circle().fill((8...13).contains(i) ? Color.lagoon:Color.secondary.opacity(0.25)).frame(width:14,height:14).frame(height:21)}
                }
            }
        }.padding(.horizontal,16).shadow(color:.black.opacity(0.08),radius:17,y:6)
        heading("Log past periods to see your history")
        Text("Add a date if you remember it. You can correct your entries later.").font(.callout).multilineTextAlignment(.center).foregroundStyle(.secondary)
        Spacer(minLength:36)
        FloAction("Log past periods",id:"setup-dates",compact:true){go(.date)}
        Button("About Apple Health"){healthDetails=true}.font(.callout.bold()).foregroundStyle(.primary)
    }
    @ViewBuilder var dateForm:some View {
        heading(reviewing ? "Check the days we’ve selected":"Tap the day when your last period started").padding(.top,24)
        if reviewing {
            Text("Adjust this suggested range before confirming.").font(.footnote)
        }
        HStack {
            CircleButton("chevron.left","Previous month",id:"setup-previous-month"){monthOffset-=1}
            Spacer()
            if monthOffset<0 {
                Button("Back to Today"){monthOffset=0}.font(.caption.bold()).accessibilityIdentifier("setup-today")
            }
            Spacer()
            CircleButton("chevron.right","Next month",id:"setup-next-month"){monthOffset+=1}.disabled(monthOffset==0)
        }.padding(.horizontal,9)
        WeekLabels()
        MonthGrid(month:journal.today.monthStart.addingMonths(monthOffset),today:journal.today,recorded:selected,editing:true) {date in
            guard date<=journal.today else{return}
            if reviewing {
                if selected.contains(date.ordinal) {selected.remove(date.ordinal)} else {selected.insert(date.ordinal)}
            } else {
                let last=min(date.ordinal+4,journal.today.ordinal)
                selected=Set(date.ordinal...last)
                reviewing=true
            }
        }
        if reviewing {
            FloAction("Confirm",id:"setup-confirm",enabled:!selected.isEmpty,action:advance).padding(.horizontal,16)
        } else {
            Button("I don’t remember",action:skip).font(.callout.bold()).frame(minHeight:45).accessibilityIdentifier("unknown-date")
        }
    }
    @ViewBuilder var reading:some View {
        if page == .summary {
            ZStack {
                Wave().stroke(Color.lagoon.opacity(0.7),lineWidth:4).frame(height:176)
                VStack(spacing:31) {
                    ChargeGraphic(value:65,size:116).rotationEffect(.degrees(-12))
                    HStack{ForEach(["Calendar","Entry","History"],id:\.self){s in Text(s).font(.footnote.bold()).padding(9).background(Color.raisedPaper,in:.capsule)}}
                }
            }.frame(height:318)
            heading("\(profile.nickname.capitalized), you’ve recorded \(selected.count) \(selected.count==1 ? "day":"days")")
            Text("The first day you select is the start of your logged period. Future calendar dates are estimates.").multilineTextAlignment(.center).foregroundStyle(.secondary)
        } else {
            ZStack {
                Ellipse().stroke(Color.rose.opacity(0.4),style:StrokeStyle(lineWidth:2,dash:[4,7])).frame(width:282,height:87).rotationEffect(.degrees(12))
                ChargeGraphic(value:43,size:100)
            }
            heading("Building your timeline")
            Text("You can adjust your history and your estimate settings whenever you like.").multilineTextAlignment(.center).foregroundStyle(.secondary)
        }
    }
    @ViewBuilder var symptomSelection:some View {
        Text("A quick check-in for today.").font(.footnote).foregroundStyle(.secondary).padding(.top,52)
        heading("\(profile.nickname.capitalized), how do you feel today?")
        Text("Select your symptoms").foregroundStyle(.secondary)
        LazyVGrid(columns:Array(repeating:GridItem(.flexible()),count:3),spacing:18) {
            ForEach(["Cramps","Fatigue","Bloating","Tender breasts","Backache","None of these"],id:\.self){tag in
                SymptomChoice(tag:tag,selected:tag=="None of these" ? none:symptoms.contains(tag),large:true){
                    if tag=="None of these" {none.toggle();symptoms=[]}
                    else {none=false;TagShelf.select(tag,in:&symptoms)}
                }
            }
        }.padding(.top,24)
    }
    @ViewBuilder var partnerCard:some View {
        JournalCover(item:JournalLesson.get("plans")).frame(height:267).clipShape(.rect(cornerRadius:22))
        heading("Share an example with a partner")
        Text("OpenFlo for Partners").font(.title2.bold()).foregroundStyle(Color.rose)
        VStack(alignment:.leading,spacing:14){
            Label("Try a local pairing example with a fictional profile.",systemImage:"checkmark.circle.fill")
            Label("You control which sample fields appear.",systemImage:"checkmark.circle.fill")
            Label("No message or personal information is sent.",systemImage:"checkmark.circle.fill")
        }.font(.callout).tint(Color.rose)
        Spacer(minLength:12)
        FloAction("Invite my partner",id:"setup-invite",compact:true){invite=true}
        Button("I’m not interested",action:skip).bold().frame(minHeight:42).foregroundStyle(.primary).accessibilityIdentifier("setup-no-invite")
    }
    @ViewBuilder var heightEntry:some View {
        let inches=profile.height ?? 62
        heading("How tall are you?").padding(.top,45)
        Text("Optional profile detail. You can change it later.").font(.callout).foregroundStyle(.secondary).multilineTextAlignment(.center)
        Text("\(inches/12) ft \(inches%12) in").floHeading(28).padding(12).frame(maxWidth:.infinity).background(Color.quiet,in:.rect(cornerRadius:7)).padding(.top,74)
        Spacer(minLength:35)
        HStack(spacing:0) {
            Picker("Feet",selection:Binding(get:{(profile.height ?? 62)/12},set:{profile.height=$0*12+(profile.height ?? 62)%12})){
                ForEach(2...8,id:\.self){Text("\($0) ft").tag($0)}
            }.accessibilityIdentifier("height-feet")
            Picker("Inches",selection:Binding(get:{(profile.height ?? 62)%12},set:{profile.height=((profile.height ?? 62)/12)*12+$0})){
                ForEach(0...11,id:\.self){Text("\($0) in").tag($0)}
            }.accessibilityIdentifier("height-inches")
        }.pickerStyle(.wheel).padding(10).background(Color.raisedPaper,in:.rect(cornerRadius:22))
    }
    @ViewBuilder var sleepQuestions:some View {
        if page == .night {
            JournalCard{heading("Finally, let’s look at your sleep")}
            ZStack {
                Wave().stroke(Color.lavender,lineWidth:13).frame(width:275,height:170).rotationEffect(.degrees(36))
                ChargeGraphic(value:66,size:99,night:true).offset(x:-83,y:76)
                SoftIcon(symbol:"moon.stars.fill",color:.lavender,size:81,solid:true).offset(x:82,y:-89)
            }.frame(height:379)
        } else if page == .sleep {
            ChargeGraphic(value:75,size:97,night:true).rotationEffect(.degrees(-12)).padding(.vertical,30)
            VStack(spacing:12) {
                heading("How many hours of sleep do you usually get?").padding(.vertical,15)
                ForEach(0..<4,id:\.self) {n in
                    wide(["Less than 6 hours","6–7 hours","7–9 hours","More than 9 hours"][n],id:"sleep-choice-\(n)"){
                        profile.sleepTarget=[5.5,6.5,8,9.5][n]
                        advance()
                    }
                }
            }.padding(16).background(Color.raisedPaper,in:.rect(cornerRadius:24))
        } else {
            ZStack {
                Circle().stroke(Color.lavender.opacity(0.7),lineWidth:14)
                Text("Sleep").font(.largeTitle.bold()).foregroundStyle(.white)
                ChargeGraphic(value:70,size:96,night:true).rotationEffect(.degrees(-24)).offset(x:97,y:79)
            }.frame(width:210,height:210).padding(.vertical,55)
            VStack(spacing:15) {
                heading("Your evenings, your routine")
                Text("Log how you slept and how you felt the next day. Look back over the week whenever you want.").multilineTextAlignment(.center)
            }.padding(23).background(Color.raisedPaper,in:.rect(cornerRadius:24))
        }
    }
    @ViewBuilder var recap:some View {
        if page == .customizing {
            Image(systemName:"rosette").font(.system(size:125)).foregroundStyle(Color.lavender)
            heading("Your journal is taking shape")
            ZStack {
                Circle().stroke(Color.quiet,lineWidth:7)
                Circle().trim(from:0,to:progress).stroke(Color.rose,style:StrokeStyle(lineWidth:7,lineCap:.round)).rotationEffect(.degrees(-90))
                Text("\(Int(progress*100))%").floHeading(21)
            }.frame(width:99,height:99).padding(.top,51)
            Text("Putting together your choices…").font(.caption)
        } else {
            heading("When you log, you can look back")
            HStack(alignment:.bottom,spacing:2) {
                compareCard(title:"Today",lines:["Record a date","Write a note","Check in"],value:28,bright:false)
                compareCard(title:"Over time",lines:["Calendar history","Personal patterns","Activity trends","Visit report"],value:91,bright:true)
            }.shadow(color:.black.opacity(0.065),radius:14,y:7)
        }
    }
    private func compareCard(title:String,lines:[String],value:Int,bright:Bool)->some View {
        VStack(spacing:21) {
            Text(title).font(.title3.bold()).foregroundStyle(bright ? Color.rose:.secondary)
            ForEach(lines,id:\.self){line in
                Label(line,systemImage:"checkmark.circle.fill").font(.footnote).frame(maxWidth:.infinity,alignment:.leading)
                    .foregroundStyle(bright ? Color.primary:.secondary)
            }
            ChargeGraphic(value:value,size:68)
        }.padding(12).background(Color.raisedPaper,in:.rect(cornerRadius:15))
    }
    @ViewBuilder var pledge:some View {
        VStack(spacing:18) {
            Spacer(minLength:10)
            heading("I, \(profile.nickname), will take a moment for myself.")
            Text("I’ll listen to my body and go at my own pace.").font(.callout).multilineTextAlignment(.center)
            Spacer(minLength:12)
            ZStack {
                Circle().fill(Color.rose.opacity(0.15)).frame(width:162,height:162)
                Circle().fill(Color.rose.gradient).frame(width:119,height:119).shadow(color:Color.rose.opacity(0.5),radius:22)
                Image(systemName:"fingerprint").font(.system(size:57)).foregroundStyle(.white)
            }
            .scaleEffect(note ? 1.13:1)
            .animation(reduce ? nil:.easeOut(duration:0.35),value:note)
            .contentShape(.circle)
            .onLongPressGesture(minimumDuration:1.35,maximumDistance:32,perform:sign, onPressingChanged:{note=$0})
            .accessibilityElement(children:.ignore).accessibilityLabel("Hold to confirm").accessibilityAddTraits(.isButton)
            .accessibilityAction{sign()}.accessibilityIdentifier("setup-seal")
            Text("Touch and hold to confirm").font(.callout.bold()).foregroundStyle(Color.raspberry)
            Button("Continue without holding",action:sign).font(.footnote).frame(minHeight:44).accessibilityIdentifier("pledge-alternate")
        }.padding(.horizontal,23).padding(.vertical,25)
    }
    private func sign(){
        guard !expanding else{return}
        if reduce {go(.plan);return}
        expanding=true
        Task {@MainActor in
            try? await Task.sleep(for:.milliseconds(60))
            withAnimation(.easeInOut(duration:0.62)){seal=true}
            try? await Task.sleep(for:.seconds(1.2))
            expanding=false
            seal=false
            go(.plan)
        }
    }
}
