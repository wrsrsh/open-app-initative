import SwiftUI

struct DailyQuestions: View {
    @ObservedObject var orbit: Companion
    @Environment(\.dismiss) private var dismiss
    @State private var goal = ""
    @State private var editing = false
    @State private var editDay = ""
    @State private var showingTrail = false

    var body: some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            let height = proxy.size.height + proxy.safeAreaInsets.top + proxy.safeAreaInsets.bottom
            let top = max(12,proxy.safeAreaInsets.top + 7)
            TimelineView(.everyMinute) { tick in
                let day = SkyDiary.day(tick.date)
                let trail = QuestionTrail(orbit.diary,day:day)
                ScrollView {
                    VStack(spacing:0) {
                        QuestionSky(name:orbit.diary.name,completed:trail.completed)
                            .frame(height:min(340,max(222,height * 0.342)))
                        prompts(trail,width:width)
                        journey(day:day,trail:trail)
                    }
                }
                .background(Color.orbit(0xe9e7e2))
                .overlay(alignment:.topLeading) {
                    Button { dismiss() } label: {
                        Image(systemName:"chevron.left")
                            .font(.system(size:17,weight:.medium))
                            .foregroundStyle(Color.midnight)
                            .frame(width:36,height:36).background(.white.opacity(0.79),in:Circle())
                            .frame(width:48,height:48).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain).accessibilityLabel("Done").accessibilityIdentifier("done")
                    .padding(.top,top).padding(.leading,16)
                }
                .ignoresSafeArea(edges:.top)
            }
        }
        .preferredColorScheme(.dark)
        .foregroundStyle(Color.midnight)
        .sheet(isPresented:$editing) { intentionEditor }
    }

    private func prompts(_ trail: QuestionTrail, width: CGFloat) -> some View {
        let inset = min(32,width * 0.075)
        return VStack(alignment:.leading,spacing:19) {
            Text("Today’s questions").font(.headline)
                .padding(.leading,inset).padding(.top,31)
            if showingTrail { trailList(trail).padding(.horizontal,inset) }
            ScrollView(.horizontal) {
                HStack(spacing:15) {
                    ForEach(trail.steps) { step in
                        question(step, width:min(390,width*0.835))
                    }
                }.scrollTargetLayout().padding(.horizontal,inset)
            }
            .accessibilityIdentifier("questions.carousel")
            .scrollTargetBehavior(.viewAligned).scrollIndicators(.hidden)
            .padding(.vertical,3)
        }
        .padding(.bottom,24)
        .background(Color.orbit(0xf0eee9))
        .overlay(alignment:.topTrailing) {
            Button { showingTrail.toggle() } label: {
                ZStack {
                    Circle().fill(Color.orbit(0xf0eee9))
                    Circle().stroke(Color.midnight.opacity(0.19),lineWidth:4).padding(10)
                    Circle().trim(from:0,to:CGFloat(trail.completed)/3)
                        .stroke(Color.orbit(0x6294ae),style:StrokeStyle(lineWidth:4,lineCap:.round))
                        .rotationEffect(.degrees(-90)).padding(10)
                    if trail.completed == 3 {
                        Image(systemName:"checkmark").font(.subheadline.bold())
                    } else {
                        Text(String(trail.level)).font(.subheadline.bold())
                    }
                }.frame(width:56,height:56)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(showingTrail ? "Hide today’s journey" : "Show today’s journey")
            .accessibilityValue("\(trail.completed) of 3 answered")
            .accessibilityIdentifier("questions.progress")
            .padding(.trailing,27).offset(y:-17)
        }
    }

    private func question(_ step: QuestionTrail.Step, width: CGFloat) -> some View {
        let answered = step.state == .answered
        let name = answered ? "Revisit" : step.state == .skipped ? "Try again" : "Start"
        return VStack(alignment:.leading,spacing:20) {
            HStack(alignment:.top,spacing:20) {
                Text(step.question)
                    .font(.system(.title3,design:.serif)).fixedSize(horizontal:false,vertical:true)
                    .frame(maxWidth:.infinity,alignment:.leading)
                Image(systemName:step.concealed ? "lock.fill" : "text.bubble.fill")
                    .font(.title2).foregroundStyle(Color.orbit(0x464759))
            }
            Spacer(minLength:12)
            HStack {
                if step.state == .waiting {
                    Button { orbit.diary.skip(step.thread) } label: {
                        HStack(spacing:4) {
                            Image(systemName:"arrow.turn.up.forward").font(.title2.bold())
                            Text("Skip").font(.footnote)
                        }
                        .frame(minHeight:44)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain).foregroundStyle(Color.orbit(0x874459))
                    .accessibilityIdentifier("skip.\(step.id)")
                } else {
                    Label(answered ? "Answered" : "Skipped",systemImage:answered ? "checkmark" : "arrow.forward")
                        .font(.footnote)
                }
                Spacer()
                Button { orbit.open(step.thread) } label: {
                    Text(name).font(.headline).foregroundStyle(.white)
                        .padding(.horizontal,20).frame(minHeight:44)
                        .background(Color.orbit(0x414151),in:Capsule())
                }
                .buttonStyle(.plain).accessibilityLabel(name).accessibilityIdentifier("answer.\(step.id)")
            }
        }
        .padding(15).frame(width:width).frame(minHeight:168,alignment:.leading)
        .background(Color.orbit([0xffe2e9,0xe4e4fe,0xd4edf6][step.id]),in:RoundedRectangle(cornerRadius:17))
        .overlay(RoundedRectangle(cornerRadius:17).stroke(Color.black.opacity(0.036),lineWidth:1))
        .shadow(color:.black.opacity(0.047),radius:5,y:3)
    }

    private func trailList(_ trail: QuestionTrail) -> some View {
        VStack(alignment:.leading,spacing:3) {
            ForEach(trail.steps) { step in
                Button { orbit.open(step.thread) } label: {
                    HStack(spacing:12) {
                        Image(systemName:step.concealed ? "lock" : symbol(step))
                            .frame(width:20)
                        Text(step.question).font(.subheadline).multilineTextAlignment(.leading)
                        Spacer()
                        Image(systemName:"chevron.right").font(.footnote)
                    }
                    .frame(minHeight:42).padding(.horizontal,12).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("journey.open.\(step.id)")
            }
        }.padding(.vertical,6).background(Color.ivory,in:RoundedRectangle(cornerRadius:17))
    }

    private func symbol(_ step: QuestionTrail.Step) -> String {
        switch step.state {
        case .waiting: "circle"
        case .answered: "checkmark.circle.fill"
        case .skipped: "arrow.forward.circle"
        }
    }

    private func journey(day: String, trail: QuestionTrail) -> some View {
        VStack(spacing:24) {
            Text("YOUR JOURNEY SO FAR")
                .font(.system(size:12,weight:.medium)).tracking(0.4)
                .foregroundStyle(Color.midnight.opacity(0.69))
            HStack(spacing:15) {
                Button {
                    if let step = trail.suggestion { orbit.open(step.thread) }
                    else { showingTrail = true }
                } label: {
                    VStack(spacing:2) {
                        Text(trail.suggestion == nil ? "View your questions" : "We’ll choose for you")
                            .font(.subheadline.weight(.medium)).multilineTextAlignment(.center)
                            .padding(.horizontal,13).padding(.top,15)
                        Spacer(minLength:0)
                        ZStack(alignment:.bottom) {
                            LittlePlanet(time:4).frame(width:95,height:95).offset(x:-26,y:8)
                            Mica(time:2).frame(width:92,height:92).offset(x:24,y:4)
                            circle("plus").offset(y:-10)
                        }.accessibilityHidden(true)
                    }.frame(maxWidth:.infinity,minHeight:160)
                        .background(.white.opacity(0.56))
                        .clipShape(RoundedRectangle(cornerRadius:19))
                }
                .accessibilityIdentifier("journey.choose")
                Button {
                    editDay = day
                    goal = orbit.diary.intentions[day] ?? ""
                    editing = true
                } label: {
                    VStack(alignment:.leading,spacing:10) {
                        Text(orbit.diary.intentions[day] ?? "Set an intention for today")
                            .font(.system(.body,design:.serif)).lineLimit(4)
                            .multilineTextAlignment(.leading)
                        Spacer(minLength:3)
                        circle("pencil").frame(maxWidth:.infinity)
                    }.padding(16).frame(maxWidth:.infinity,minHeight:160)
                        .background(Color.ivory,in:RoundedRectangle(cornerRadius:19))
                }
                .accessibilityIdentifier("intention")
            }
            .buttonStyle(.plain)
            .padding(.horizontal,22)
        }.padding(.top,27).padding(.bottom,24)
    }

    private func circle(_ name: String) -> some View {
        Image(systemName:name).font(.system(size:18,weight:.bold))
            .frame(width:36,height:36).foregroundStyle(.white)
            .background(Color.midnight,in:Circle())
            .overlay(Circle().stroke(Color.white.opacity(0.65),lineWidth:2))
    }

    private var intentionEditor: some View {
        NavigationStack {
            Form {
                Section("Today I’d like to…") {
                    TextField("Intention", text: $goal, axis: .vertical)
                        .lineLimit(2...5).accessibilityIdentifier("intention.text")
                }
                Section("Try one") {
                    ForEach(["Go outside before lunch", "Write to an old friend", "Make time for one song"], id: \.self) { suggestion in
                        Button(suggestion) { goal = suggestion }
                    }
                }
            }
            .navigationTitle("Set an intention").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { editing = false } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        orbit.diary.setIntention(goal, day: editDay)
                        editing = false
                    }.disabled(goal.count > 140).accessibilityIdentifier("intention.save")
                }
            }
        }.presentationDetents([.medium, .large])
        .preferredColorScheme(.light)
    }
}

private struct QuestionSky: View {
    let name: String
    let completed: Int

    var body: some View {
        GeometryReader { proxy in
            let w = proxy.size.width, h = proxy.size.height
            let diameter = min(w * 0.45,h * 0.65)
            ZStack {
                LinearGradient(colors:[.orbit(0x272637),.orbit(0x242438),.orbit(0x383957)],
                               startPoint:.top,endPoint:.bottom)
                Circle().fill(Color.orbit(0x996269).opacity(0.79))
                    .frame(width:diameter,height:diameter).blur(radius:19)
                    .position(x:w*0.344,y:h*0.24)
                Circle().fill(Color.orbit(0x35749e).opacity(0.91))
                    .frame(width:diameter,height:diameter).blur(radius:18)
                    .position(x:w*0.638,y:h*0.24)
                if completed > 0 {
                    let soften = CGFloat(3 - completed) * 3.5
                    LittlePlanet(time:4).frame(width:diameter*0.91)
                        .blur(radius:soften).position(x:w*0.311,y:h*0.357)
                        .accessibilityHidden(true)
                    Mica(time:2).frame(width:diameter*0.77)
                        .blur(radius:soften).position(x:w*0.68,y:h*0.357)
                        .accessibilityHidden(true)
                }
                HStack(spacing:0) {
                    Text(name).frame(maxWidth:.infinity)
                    Text("Mica").frame(maxWidth:.infinity)
                }
                .font(.system(.title3,design:.serif,weight:.medium))
                .lineLimit(1).minimumScaleFactor(0.60)
                .foregroundStyle(.white)
                .frame(width:w*0.751)
                .position(x:w/2,y:h*0.735)
                Text(completed == 3 ? "TODAY’S PAIR" : completed == 0 ? "ANSWER TO REVEAL TODAY’S PAIR" : "\(completed) OF 3 ANSWERED")
                    .font(.system(size:11,weight:.medium)).tracking(1.2)
                    .foregroundStyle(.white.opacity(0.81))
                    .position(x:w/2,y:h*0.875)
                    .accessibilityIdentifier("questions.caption")
            }
        }
        .clipped()
    }
}
