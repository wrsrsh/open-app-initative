import SwiftUI

/// A local walkthrough. No StoreKit request or transaction is created.
struct SamplePlans: View {
    let desk: ForecastDesk
    let reduced: Bool
    @State private var expanded = false
    @State private var bundle = false
    @State private var yearly = true
    @State private var stage = Stage.choose
    @State private var alert: ResultNotice?
    @State private var comparing = false
    @State private var began = Date()
    @State private var moved = Date()

    private enum Stage { case choose, checking, coin, drop, sparks }
    private enum ResultNotice: Int, Identifiable {
        case selected, restored, missing
        var id: Int { rawValue }
    }
    private var selectedPlan: DemoOffer { .selected(bundle:bundle,yearly:yearly) }
    private var accent: Color { bundle ? Color(weather:0xB82BDF) : Color(weather:0xFFBA02) }
    private var checking: Bool { stage == .checking }

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            let s = min(w/392,h/755)
            ZStack {
                LinearGradient(colors:[Color(weather:0xE4E2E5),Color(weather:0xE4E2E5),Color(weather:0xD2CFD2)],startPoint:.top,endPoint:.bottom)
                if stage == .choose || stage == .checking {
                    TimelineView(.animation(minimumInterval:1.0/30,paused:reduced || comparing || alert != nil)) { tick in
                        let seconds = reduced ? 1.0 : tick.date.timeIntervalSince(began)
                        let turn = seconds * 1.12
                        ZStack {
                            PlanToken(turn:turn-0.26*sin(turn*2),side:298*s)
                            Glints(seconds:seconds)
                        }
                        .frame(width:w,height:340*s)
                    }
                    .offset(y:-75*s)
                    .accessibilityHidden(true).allowsHitTesting(false)
                    marketing(s)
                        .disabled(checking)
                    VStack {
                        Spacer()
                        planPanel(s)
                    }
                } else {
                    reward(w,h,s)
                }
            }
            .foregroundStyle(.black)
            .buttonStyle(.plain)
            .clipShape(.rect(topLeadingRadius:13,topTrailingRadius:13))
            .padding(.top,11)
        }
        .background {
            VStack(spacing:0) {
                Color.black
                if stage == .choose || stage == .checking { Color.white }
                else { Color(weather:0xD2CFD2) }
            }
            .ignoresSafeArea()
        }
        .alert(item:$alert) { outcome in
            switch outcome {
            case .selected:
                Alert(title:Text("Demo unlocked"),message:Text("No payment was made."),
                      dismissButton:.default(Text("OK")) { stage = .coin })
            case .restored:
                Alert(title:Text("Demo restored"),message:Text(desk.atlas.demoPlan ?? ""),
                      dismissButton:.default(Text("OK")) { stage = .coin })
            case .missing:
                Alert(title:Text("No saved demo"),message:Text("You can try any plan for free."),dismissButton:.default(Text("OK")))
            }
        }
        .environment(\.colorScheme,.light)
        .sheet(isPresented:$comparing) {
            OfferReview(selection:selectedPlan) { choice in
                bundle = choice.bundle
                yearly = choice.yearly
                expanded = true
            }
        }
        .task(id:stage) { await advance() }
    }

    private func marketing(_ s: CGFloat) -> some View {
        VStack(spacing:0) {
            HStack {
                Button("RESTORE") { alert = desk.atlas.demoPlan == nil ? .missing : .restored }
                    .font(.weatherMono(13*s)).frame(height:44)
                    .accessibilityIdentifier("demo-restore")
                Spacer()
                Text("DEMO · NO CHARGE").font(.weatherMono(11*s,bold:true))
                Spacer()
                Button { desk.pane = .settings } label: {
                    Image(systemName:"xmark").font(.system(size:19*s)).frame(width:44,height:44)
                }.accessibilityLabel("Close demo").accessibilityIdentifier("demo-close")
            }.padding(.leading,20*s).padding(.trailing,13*s).padding(.top,7*s)
            VStack(alignment:.leading,spacing:5*s) {
                Text(bundle ? "More color.\nMore detail." : "Your weather.\nYour colors.").font(.display(41*s)).tracking(-1.2*s).lineSpacing(-9*s)
                    .lineLimit(2).minimumScaleFactor(0.87)
                    .padding(.bottom,9*s)
                feature("cloud.sun.rain.fill","Daily weather",.blue,s)
                feature("hexagon.fill","Skins",.purple,s)
                feature("chart.xyaxis.line","Hourly charts",.pink,s)
                feature("map.fill","Saved places",.green,s)
                feature("sparkles","No ads",.red,s)
                Button {
                    comparing = true
                } label: {
                    Text("SEE PLAN DETAILS  ↗").font(.weatherMono(12*s)).opacity(0.65).padding(.leading,35*s).padding(.vertical,9*s)
                }
                .accessibilityIdentifier("demo-details")
            }
            .frame(width:267*s,alignment:.leading).padding(.top,6*s)
            Spacer(minLength:0)
        }
    }

    private func feature(_ icon:String,_ text:String,_ color:Color,_ s:CGFloat) -> some View {
        HStack(spacing:10*s) {
            Image(systemName:icon).font(.system(size:21*s,weight:.black)).foregroundStyle(color).frame(width:25*s,height:25*s)
            Text(text).font(.display(20*s))
        }.shadow(color:.white.opacity(0.6),radius:4)
    }

    private func planPanel(_ s: CGFloat) -> some View {
        VStack(spacing:11*s) {
            VStack(spacing:16*s) {
                if expanded {
                    HStack(spacing:0) {
                        option(false,"App",s)
                        option(true,"Super",s)
                    }.background(Color(white:0.94),in:Capsule())
                    VStack(spacing:11*s) {
                        if bundle { choice(false,s) }
                        choice(true,s)
                    }.frame(height:183*s)
                } else {
                    Text("App").font(.system(size:15*s,weight:.black))
                        .padding(.horizontal,15*s).padding(.vertical,7*s).background(accent,in:Capsule())
                    Text("Demo · " + DemoOffer.app.summary).font(.system(size:15*s))
                }
            }.opacity(checking ? 0.36 : 1).allowsHitTesting(!checking)
            Button { if !checking { stage = .checking } } label: {
                Group {
                    if checking { ProgressView().tint(.white) }
                    else { Text("Continue").font(.display(17*s)).foregroundStyle(.white) }
                }
                .frame(maxWidth:.infinity).frame(height:55*s)
                .background(.black,in:Capsule())
            }
            .allowsHitTesting(!checking)
            .accessibilityLabel(checking ? "Preparing demo" : "Continue")
            .accessibilityIdentifier("demo-continue")
            Button {
                if checking { stage = .choose }
                else {
                    withAnimation(reduced ? nil : .snappy(duration:0.31)) {
                        expanded.toggle()
                        if !expanded { bundle = false; yearly = true }
                    }
                }
            } label: {
                Text(checking ? "Cancel" : "All plans").font(.system(size:12*s,weight:.medium))
                    .frame(maxWidth:.infinity,minHeight:36*s)
            }
            .accessibilityIdentifier("demo-plans")
        }
        .padding(.horizontal,17*s).padding(.top,20*s).padding(.bottom,6*s)
        .background {
            Color.white.shadow(color:.black.opacity(0.07),radius:20,y:-5)
        }
    }

    private func option(_ superPlan: Bool,_ label: String,_ s: CGFloat) -> some View {
        Button { guard !checking else { return }; bundle = superPlan; yearly = true } label: {
            Text(label)
                .font(.system(size:14*s,weight:bundle == superPlan ? .heavy : .medium))
                .foregroundStyle(bundle && superPlan ? .white : .black)
                .frame(maxWidth:.infinity,minHeight:32*s)
                .background(bundle == superPlan ? accent : .clear,in:Capsule())
                .contentShape(Capsule())
        }.accessibilityIdentifier("demo-"+label)
        .accessibilityAddTraits(bundle == superPlan ? .isSelected : [])
    }

    private func choice(_ annual:Bool,_ s:CGFloat) -> some View {
        let selected = yearly == annual
        let offer = DemoOffer.selected(bundle:bundle,yearly:annual)
        return Button { if !checking { yearly = annual } } label: {
            VStack(alignment:.leading,spacing:8*s) {
                HStack {
                    Image(systemName:selected ? "checkmark.circle.fill" : "circle.fill")
                        .foregroundStyle(selected ? accent : Color(white:0.91))
                    Text((bundle ? "Super " : "") + (annual ? "Yearly" : "Monthly"))
                        .font(.display(15*s))
                    Spacer()
                    if annual && bundle {
                        Text("\(DemoOffer.annualDiscount)% OFF").font(.display(10*s))
                            .foregroundStyle(selected ? .white : .black)
                            .padding(6*s).background(selected ? accent : Color(white:0.92),in:Capsule())
                    }
                }
                Text("Demo · " + offer.summary)
                    .font(.system(size:14*s))
            }
            .padding(.horizontal,16*s).frame(height:77*s)
            .overlay { RoundedRectangle(cornerRadius:16*s).stroke(selected ? accent : Color(white:0.92),lineWidth:2) }
            .contentShape(Rectangle())
        }
        .accessibilityIdentifier(annual ? "demo-yearly" : "demo-monthly")
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func reward(_ w:CGFloat,_ h:CGFloat,_ s:CGFloat) -> some View {
        ZStack {
            ZStack {
                Rectangle().fill(.white.opacity(0.45)).frame(width:137*s,height:13*s)
                Rectangle().fill(Color(white:0.2)).frame(width:123*s,height:9*s).offset(y:3*s)
            }
            .rotationEffect(.degrees(-16))
            .position(x:w/2,y:h*0.708)
            TimelineView(.animation(minimumInterval:1.0/30,paused:reduced)) { tick in
                let seconds = reduced ? 0.0 : tick.date.timeIntervalSince(moved)
                let progress = stage == .drop ? min(1,max(0,seconds/1.1)) : 0
                ZStack {
                    Glints(seconds:reduced ? 1 : tick.date.timeIntervalSince(began))
                    if stage == .coin || stage == .drop {
                        PlanToken(turn:0.8+0.22*sin(seconds*2.1),side:188*s)
                            .position(x:w*0.5,y:h*(0.427+0.206*progress*progress))
                            .mask {
                                Rectangle().frame(height:h*0.715).frame(height:h,alignment:.top)
                            }
                    } else {
                        rays(s,seconds:seconds)
                            .position(x:w*0.5,y:h*0.685)
                    }
                }
            }
            .allowsHitTesting(false).accessibilityHidden(true)
            if stage == .coin {
                Button {
                    if desk.atlas.effects { UIImpactFeedbackGenerator(style:.medium).impactOccurred() }
                    moved = Date()
                    stage = reduced ? .sparks : .drop
                } label: {
                    VStack(spacing:8*s) {
                        Text("TAP TO").font(.weatherMono(13*s))
                        Text("INSERT\nCOIN").font(.weatherMono(32*s,bold:true))
                        Color.clear.frame(height:214*s)
                    }
                    .foregroundStyle(Color(white:0.4))
                    .frame(width:226*s).contentShape(Rectangle())
                }
                .position(x:w*0.5,y:h*0.346)
                .accessibilityLabel("Insert coin")
                .accessibilityIdentifier("demo-insert")
            }
        }
        .overlay(alignment:.topTrailing) {
            Button { desk.pane = nil } label: {
                HStack(spacing:5*s) {
                    Text("SKIP").font(.weatherMono(12*s))
                    Image(systemName:"xmark").font(.system(size:15*s,weight:.medium))
                }
                    .frame(width:max(76*s,68),height:48)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("Skip animation")
            .accessibilityIdentifier("demo-skip")
        }
    }

    private func rays(_ s:CGFloat,seconds:Double) -> some View {
        let time = reduced ? 0.42 : min(1,max(0,seconds/1.35))
        return ZStack {
            ForEach(0..<21,id:\.self) { index in
                Rectangle()
                    .fill(.white)
                    .frame(width:4*s,height:CGFloat(18+(index*31)%54)*s)
                    .offset(y:-s*CGFloat(45+((index*17)%95)+Int(time*110)))
                    .rotationEffect(.degrees(Double(index*10-100)))
            }
        }.opacity(1-time*time)
    }

    private func advance() async {
        do {
            switch stage {
            case .checking:
                try await Task.sleep(for:.seconds(2.2))
                guard stage == .checking else { return }
                desk.change { $0.demoPlan = selectedPlan.rawValue }
                // Keep the chosen card and spinner in place until the local
                // confirmation is acknowledged. Nothing is charged or sent.
                alert = .selected
            case .drop:
                try await Task.sleep(for:.seconds(1.18))
                if desk.atlas.effects { UINotificationFeedbackGenerator().notificationOccurred(.success) }
                moved = Date()
                stage = .sparks
            case .sparks:
                try await Task.sleep(for:.seconds(1.7))
                desk.pane = nil
            default: break
            }
        } catch { /* Changing panes or tapping Cancel ends the local preview. */ }
    }
}


private struct OfferReview: View {
    @Environment(\.dismiss) private var dismiss
    @State private var selection: DemoOffer
    let accept: (DemoOffer) -> Void

    init(selection: DemoOffer,accept: @escaping (DemoOffer) -> Void) {
        _selection = State(initialValue:selection)
        self.accept = accept
    }

    private var accent: Color {
        selection.bundle ? Color(weather:0x9C20C8) : Color(weather:0x925200)
    }

    var body: some View {
        NavigationStack {
            VStack(spacing:8) {
                ScrollView {
                    VStack(alignment:.leading,spacing:18) {
                        Text("DEMO · NO CHARGE").font(.weatherMono(12,bold:true))
                            .foregroundStyle(accent)
                        Text("Compare the\nexamples.").font(.display(37)).tracking(-1.1).lineSpacing(-7)
                        Text("These prices are fictional. All forecasts and skins work with any choice.")
                            .font(.subheadline).foregroundStyle(.secondary)
                        ForEach(DemoOffer.allCases) { offer in row(offer) }
                        Text(verbatim:"12 MONTHS · " + DemoOffer.money(selection.annualCents))
                            .font(.weatherMono(15,bold:true))
                            .accessibilityIdentifier("demo-annual-total")
                        Text(selection.yearly ? "The monthly figure rounds the example year to the nearest cent per month."
                             : "This total covers twelve sample months at the same price.")
                            .font(.footnote).foregroundStyle(.secondary)
                    }.padding(20)
                }
                Button {
                    accept(selection)
                    dismiss()
                } label: {
                    Text("Use this example").font(.display(17))
                        .foregroundStyle(.white).frame(maxWidth:.infinity,minHeight:52)
                        .background(.black,in:Capsule())
                }
                .buttonStyle(.plain).accessibilityIdentifier("demo-review-apply")
                .padding(.horizontal,20)
                Text("Continue will save only your choice on this device.")
                    .font(.caption).multilineTextAlignment(.center).foregroundStyle(.secondary)
                    .padding(.bottom,10)
            }
            .navigationTitle("Plan details")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement:.cancellationAction) {
                    Button("Cancel") { dismiss() }.accessibilityIdentifier("demo-review-cancel")
                }
            }
        }.preferredColorScheme(.light)
    }

    private func row(_ offer: DemoOffer) -> some View {
        let selected = selection == offer
        return Button { selection = offer } label: {
            HStack(spacing:14) {
                Image(systemName:selected ? "checkmark.circle.fill" : "circle")
                    .font(.title3).foregroundStyle(selected ? accent : Color(white:0.73))
                VStack(alignment:.leading,spacing:5) {
                    Text(offer.rawValue).font(.display(17))
                    Text(offer.summary).font(.subheadline.monospacedDigit())
                }
                Spacer(minLength:0)
            }
            .padding(15)
            .background(selected ? accent.opacity(0.055) : Color.clear,in:RoundedRectangle(cornerRadius:17))
            .overlay(RoundedRectangle(cornerRadius:17).stroke(selected ? accent : Color(white:0.9),lineWidth:1.5))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityIdentifier("demo-review-" + offer.rawValue)
    }
}

private struct PlanToken: View {
    var turn: Double
    var side: CGFloat

    var body: some View {
        let thickness = side*0.12*sin(turn)
        let scale = max(0.03,abs(cos(turn)))
        ZStack {
            ForEach(0..<15,id:\.self) { layer in
                Circle()
                    .fill(LinearGradient(colors:[Color(weather:0xDA8500),.yellow,.white,Color(weather:0xF2AA0C),.yellow,Color(weather:0xBD6E00)],
                                         startPoint:.top,endPoint:.bottom))
                    .overlay { Circle().stroke(.black.opacity(layer%2 == 0 ? 0.18 : 0),lineWidth:0.65) }
                    .scaleEffect(x:scale, y:1)
                    .offset(x:thickness*(CGFloat(layer)/14-0.5))
            }
            ZStack {
                Circle().fill(AngularGradient(colors:[.yellow,.white,Color(weather:0xF3B712),.white,.orange,.yellow],
                                               center:.center,angle:.radians(turn)))
                Circle().fill(LinearGradient(colors:[Color(weather:0xF5A200),Color(weather:0xFFE96D),Color(weather:0xFFCA00)],
                                                startPoint:.topLeading,endPoint:.bottomTrailing)).padding(side*0.025)
                Circle().stroke(Color(weather:0xD08600).opacity(0.7),lineWidth:side*0.009)
                    .padding(side*0.05).shadow(color:.white,radius:1,y:side*0.008)
                Circle().stroke(Color(weather:0xBB7201).opacity(0.44),
                                style:StrokeStyle(lineWidth:side*0.019,dash:[side*0.004,side*0.023]))
                    .padding(side*0.093)
                    .shadow(color:.white,radius:0.6,y:side*0.008)
                Image(systemName:cos(turn) < 0 ? "sun.max.fill" : "cloud.fill")
                    .font(.system(size:side*0.47))
                    .foregroundStyle(LinearGradient(colors:[Color(weather:0xFFEB63),Color(weather:0xF5AE03)],
                                                    startPoint:.top,endPoint:.bottom))
                    .shadow(color:.white,radius:0.6,y:side*0.008)
                    .shadow(color:Color(weather:0xAD5C02),radius:1,y:-side*0.008)
            }
            .scaleEffect(x:scale,y:1)
            .offset(x:thickness/2)
        }
        .frame(width:side,height:side)
        .rotationEffect(.degrees(-10))
    }
}

private struct Glints: View {
    let seconds: Double

    var body: some View {
        GeometryReader { geo in
            ForEach(0..<8,id:\.self) { item in
                let x = Double((item*33+9)%96)/100
                let y = Double((item*21+16)%68)/100
                let intensity = max(0,sin(seconds*(1.8+0.12*Double(item))+Double(item*12)))
                Image(systemName:"sparkle").foregroundStyle(.white)
                    .font(.system(size:CGFloat(13+(item*7)%20),weight:.black))
                    .shadow(color:.white,radius:4)
                    .scaleEffect(intensity).opacity(intensity)
                    .position(x:geo.size.width*x,y:geo.size.height*y)
            }
        }
    }
}
