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
    @State private var centered: WeatherSkin?
    @State private var movedStrip = false
    @State private var applying = false

    init(desk: ForecastDesk,initial: WeatherSkin,reduced: Bool) {
        self.desk = desk
        self.reduced = reduced
        _selection = State(initialValue:initial)
        _centered = State(initialValue:initial)
    }

    private var index: Int { WeatherSkin.allCases.firstIndex(of:selection) ?? 0 }
    private var combined: Bool { selection == .play ? !showingSky : showingSky }

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            let s = min(w/393, h/755)
            ZStack {
                (selection == .play ? Color(weather:0xFFFCF4) : selection.background)
                    .ignoresSafeArea(edges:.bottom)
                    .clipShape(.rect(topLeadingRadius:14,topTrailingRadius:14))
                VStack(spacing:4*s) {
                    if combined {
                        SkyScene(sky:selection == .play ? .fair : .mostly,daylight:true,
                                 skin:selection,reduced:reduced)
                            .frame(width:300*s,height:184*s)
                    }
                    BigReading(text:selection == .play ? "53" : "11",skin:selection)
                        .frame(width:w * (selection == .chroma && !combined ? 1.04 : 0.94),
                               height:(combined ? 278 : 547)*s)
                    Spacer(minLength:0)
                }
                .frame(width:w)
                .padding(.top,(combined ? 21 : 49)*s)
                .contentShape(Rectangle())
                .onTapGesture { flip() }
                .accessibilityElement(children:.ignore)
                .accessibilityLabel(selection.rawValue)
                .accessibilityValue(combined ? "Weather and type" : "Type only")
                .accessibilityAction { flip() }
                .accessibilityAddTraits(.isButton)
                .accessibilityIdentifier("skin-artwork")
                .id(selection)
                .transition(.opacity)
                LinearGradient(stops:[
                    .init(color:.clear,location:0.40),
                    .init(color:(selection.light ? Color(weather:0x704F43) : Color.black).opacity(selection.light ? 0.56 : 0.15),location:0.79),
                    .init(color:selection.light ? Color(weather:0x684D43) : .black,location:1)
                ],startPoint:.top,endPoint:.bottom)
                .ignoresSafeArea(edges:.bottom).allowsHitTesting(false)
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
                        flip()
                    } label: {
                        VStack(spacing:3*s) {
                            Text(String(format:"SKN×%03d",index+1)).font(.weatherMono(12*s,bold:true))
                            Text(selection.rawValue.uppercased()).font(.narrow(34*s)).scaleEffect(x:0.76,y:1)
                            Text(selection.label.uppercased()).font(.weatherMono(12*s,bold:true))
                                .padding(.vertical,4*s).padding(.horizontal,9*s).background(.black.opacity(0.81),in:Capsule())
                            Text(selection.note.uppercased()).font(.weatherMono(12*s))
                                .multilineTextAlignment(.center).lineLimit(3).minimumScaleFactor(0.72)
                                .frame(maxWidth:340*s,minHeight:37*s)
                            Text(combined ? "→  TYPE ONLY  ←" : "→  TAP FOR MORE  ←")
                                .font(.weatherMono(11*s,bold:true))
                        }
                        .shadow(color:.black,radius:3,y:1)
                    }
                    .accessibilityValue(combined ? "Weather and type" : "Type only")
                    .accessibilityHint("Switch preview style")
                    .accessibilityLabel(selection.rawValue + ", " + selection.label)
                    .accessibilityIdentifier("skin-info")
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
                    .padding(.top,27*s).padding(.bottom,43*s)
                    badges(w,s)
                        .padding(.bottom,27*s)
                }
                .foregroundStyle(.white)
                .buttonStyle(.plain)
            }
            .padding(.top,10*s)
            .background(alignment:.top) {
                RoundedRectangle(cornerRadius:13).fill(Color(white:0.89)).frame(height:40)
                    .padding(.horizontal,17*s)
            }
            .contentShape(Rectangle())
            .simultaneousGesture(DragGesture(minimumDistance:45).onEnded { drag in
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
        ScrollView(.horizontal) {
            HStack(spacing:18*s) {
                ForEach(WeatherSkin.allCases) { skin in
                    Button { choose(skin) } label: {
                        FacetedBadge(skin:skin)
                            .frame(width:61*s,height:61*s)
                            .overlay {
                                if selection == skin { Gem().stroke(.white,lineWidth:1.5).padding(-4) }
                            }
                            .padding(6*s)
                    }
                    .id(skin)
                    .accessibilityLabel(skin.rawValue)
                    .accessibilityAddTraits(selection == skin ? .isSelected : [])
                    .accessibilityIdentifier("preview-"+skin.rawValue)
                }
            }
            .scrollTargetLayout()
        }
        .contentMargins(.horizontal,max(0,(w-73*s)/2),for:.scrollContent)
        .scrollTargetBehavior(.viewAligned)
        .scrollPosition(id:$centered,anchor:.center)
        .scrollIndicators(.hidden)
        .frame(height:79*s)
        .accessibilityIdentifier("skin-strip")
        .onScrollPhaseChange { _,phase in
            if phase == .interacting { movedStrip = true }
            if phase == .idle, movedStrip {
                movedStrip = false
                if let centered,centered != selection { choose(centered) }
            }
        }
    }

    private func flip() {
        withAnimation(reduced ? nil : .snappy(duration:0.32)) { showingSky.toggle() }
    }

    private func choose(_ next: WeatherSkin) {
        withAnimation(reduced ? nil : .easeInOut(duration:0.24)) {
            showingSky = false
            selection = next
            centered = next
        }
        if desk.atlas.effects { UISelectionFeedbackGenerator().selectionChanged() }
    }
}