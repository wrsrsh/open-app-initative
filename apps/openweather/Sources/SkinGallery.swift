import SwiftUI

private extension WeatherSkin {
    var note: String {
        switch self {
        case .graphite: "Charcoal on basalt. Quiet shadows, carved numbers."
        case .amber: "Honey, sunshine and an extra squeeze of orange."
        case .opal: "See the sky through a cloud of pearly glass."
        case .chroma: "Electric blue and molten orange along the edges of every number."
        case .dice: "A tabletop forecast with a little luck rolled in."
        case .play: "Watch the eyes. Each digit has a different personality."
        case .brass: "Polished by hand, with warm reflections on every edge."
        case .cedar: "A forest canopy carved in soft shades of green."
        case .porcelain: "A sculptural set of glazed, hand-shaped numbers."
        case .aurora: "Vivid bands of violet and blue over the night sky."
        case .wire: "A stripped-back construction drawing in silver and black."
        }
    }
}

struct SkinGallery: View {
    let desk: ForecastDesk
    let reduced: Bool
    @State private var selection: WeatherSkin
    @State private var showingSky = false
    @State private var applying = false

    init(desk: ForecastDesk,initial: WeatherSkin,reduced: Bool) {
        self.desk = desk
        self.reduced = reduced
        _selection = State(initialValue:initial)
    }

    private var index: Int { WeatherSkin.allCases.firstIndex(of:selection) ?? 0 }
    private var combined: Bool { selection == .play ? !showingSky : showingSky }

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            let s = min(w/393, h/755)
            ZStack {
                selection.background.ignoresSafeArea()
                VStack(spacing:4*s) {
                    if combined {
                        SkyScene(sky:.mostly,daylight:true,skin:selection,reduced:reduced)
                            .frame(width:283*s,height:178*s)
                    }
                    BigReading(text:selection == .play ? "53" : "11",skin:selection)
                        .frame(width:w*0.87,height:(combined ? 296 : 510)*s)
                    Spacer(minLength:0)
                }
                .padding(.top,24*s)
                .id(selection)
                .transition(.opacity)
                LinearGradient(stops:[
                    .init(color:.clear,location:0.40),
                    .init(color:(selection.light ? Color(weather:0x684D43) : Color.black).opacity(0.48),location:0.76),
                    .init(color:selection.light ? Color(weather:0x684D43) : .black,location:1)
                ],startPoint:.top,endPoint:.bottom)
                .ignoresSafeArea().allowsHitTesting(false)
                VStack(spacing:0) {
                    HStack {
                        Spacer()
                        Button { desk.pane = .settings } label: {
                            Image(systemName:"xmark").font(.system(size:14, weight:.bold))
                                .foregroundStyle(selection.light ? Color.black : Color.white)
                                .frame(width:44,height:44)
                        }.accessibilityLabel("Back to skins").accessibilityIdentifier("skin-back")
                    }.padding(.horizontal,9)
                    Spacer()
                    Button {
                        withAnimation(reduced ? nil : .snappy(duration:0.32)) { showingSky.toggle() }
                    } label: {
                        VStack(spacing:3*s) {
                            Text(String(format:"SKN×%03d",index+1)).font(.weatherMono(12*s,bold:true))
                            Text(selection.rawValue.uppercased()).font(.narrow(36*s))
                            Text(selection.label.uppercased()).font(.weatherMono(12*s,bold:true))
                                .padding(.vertical,4*s).padding(.horizontal,9*s).background(.black.opacity(0.81),in:Capsule())
                            Text(selection.note.uppercased()).font(.weatherMono(12*s))
                                .multilineTextAlignment(.center).lineLimit(3).minimumScaleFactor(0.72)
                                .frame(maxWidth:340*s,minHeight:37*s)
                            Text(combined ? "→  TYPE ONLY  ←" : "→  TAP FOR MORE  ←")
                                .font(.weatherMono(11*s,bold:true))
                        }
                        .shadow(color:.black,radius:3,y:1)
                    }.accessibilityIdentifier("skin-info")
                    Button {
                        applying = true
                        let picked = selection
                        Task {
                            await desk.wear(picked)
                            applying = false
                            desk.pane = nil
                        }
                    } label: {
                        Text(desk.atlas.skin == selection ? "CURRENT" : "WEAR IT")
                            .font(.narrow(22*s))
                            .frame(width:145*s,height:51*s)
                            .background(.black.opacity(0.12),in:Capsule())
                            .overlay { Capsule().stroke(.white,lineWidth:1.8) }
                    }
                    .disabled(applying)
                    .accessibilityIdentifier("skin-wear")
                    .padding(.vertical,27*s)
                    badges(w,s)
                        .padding(.bottom,20*s)
                }
                .foregroundStyle(.white)
                .buttonStyle(.plain)
            }
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance:45).onEnded { drag in
                let delta = drag.translation
                if delta.height > abs(delta.width) && delta.height > 64 { desk.pane = .settings }
                else if abs(delta.width) > abs(delta.height), drag.startLocation.y < h-135*s {
                    let next = (index + (delta.width < 0 ? 1 : -1) + WeatherSkin.allCases.count) % WeatherSkin.allCases.count
                    choose(WeatherSkin.allCases[next])
                }
            })
        }
    }

    private func badges(_ w: CGFloat,_ s: CGFloat) -> some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal) {
                HStack(spacing:28*s) {
                    ForEach(WeatherSkin.allCases) { skin in
                        Button { choose(skin) } label: {
                            FacetedBadge(skin:skin)
                                .frame(width:64*s,height:64*s)
                                .overlay {
                                    if selection == skin { Gem().stroke(.white,lineWidth:1.5).padding(-4) }
                                }
                                .padding(6*s)
                        }
                        .id(skin)
                        .accessibilityLabel(skin.rawValue)
                        .accessibilityIdentifier("preview-"+skin.rawValue)
                    }
                }
                .padding(.horizontal,max(0,(w-76*s)/2))
            }
            .scrollIndicators(.hidden)
            .onAppear { proxy.scrollTo(selection,anchor:.center) }
            .onChange(of:selection) { _,new in
                withAnimation(reduced ? nil : .snappy(duration:0.36)) { proxy.scrollTo(new,anchor:.center) }
            }
        }
    }

    private func choose(_ next: WeatherSkin) {
        withAnimation(reduced ? nil : .easeInOut(duration:0.24)) {
            showingSky = false
            selection = next
        }
        if desk.atlas.effects { UISelectionFeedbackGenerator().selectionChanged() }
    }
}