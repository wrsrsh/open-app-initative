import SwiftUI
import PhotosUI

struct CanvasDesk: View {
    @Bindable var session: CanvasSession
    var done: () -> Void
    @State private var sharing = false
    @State private var insertingText = false
    @State private var insertPhoto = false
    @State private var item: PhotosPickerItem?
    @State private var tip = ""
    @State private var palettePosition: CGPoint?
    @GestureState private var paletteOffset: CGSize = .zero
    @State private var dropTarget = ColorDropTarget()
    private let barHeight: CGFloat = 48

    var body: some View {
        GeometryReader { geometry in
            let compact = geometry.size.width < 650
            let height = max(1,geometry.size.height - (session.fullScreen ? 0 : barHeight))
            VStack(spacing:0) {
                if !session.fullScreen { tools(compact,width:geometry.size.width) }
                ZStack {
                    PaintCanvas(session:session,dropTarget:dropTarget)
                    if session.fullScreen {
                        Button {
                            session.fullScreen = false
                        } label: {
                            Image(systemName:"arrow.down.right.and.arrow.up.left")
                                .padding(13).background(.black.opacity(0.66),in:Circle())
                        }
                        .accessibilityLabel("Show controls")
                        .buttonStyle(.plain)
                        .padding(15)
                        .frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.bottomTrailing)
                    } else {
                        StudioRail(session:session,height:min(height*0.62,485))
                            .frame(maxWidth:.infinity,alignment:session.tools.rightHandedRail ? .trailing : .leading)
                        if session.editingTone {
                            ToneControls(session: session).modifier(DeskTray())
                                .frame(maxHeight: .infinity, alignment: .bottom)
                        } else if session.tool == .select || session.tool == .transform {
                            transformBar.frame(maxHeight:.infinity,alignment:.bottom)
                        }
                        if !tip.isEmpty {
                            Text(tip).font(.footnote.weight(.semibold)).multilineTextAlignment(.center)
                                .padding(.horizontal,14).padding(.vertical,8)
                                .background(.black.opacity(0.84),in:Capsule()).padding(.top,8)
                                .frame(maxHeight:.infinity,alignment:.top)
                                .allowsHitTesting(false)
                        }
                        if let panel = session.panel {
                            if panel != .colors || palettePosition == nil || !supportsFloatingColors(geometry.size.width, height) {
                                Color.black.opacity(0.001).ignoresSafeArea()
                                    .onTapGesture { session.panel = nil }
                            }
                            panels(panel,width:geometry.size.width,height:height)
                        }
                        DropFeedback(target:dropTarget,pigment:session.tools.color)
                    }
                }
                .frame(maxWidth:.infinity,maxHeight:.infinity)
                .clipped()
            }
            .coordinateSpace(name:"paintingDesk")
            .background {
                Canvas { context, size in
                    context.fill(Path(CGRect(origin:.zero,size:size)),with:.color(Color(white:0.153)))
                    var dots = Path()
                    for y in stride(from:0.0,to:Double(size.height),by:13) {
                        for x in stride(from:0.0,to:Double(size.width),by:13) {
                            dots.addEllipse(in:CGRect(x:x,y:y,width:1.4,height:1.4))
                        }
                    }
                    context.fill(dots,with:.color(.black.opacity(0.32)))
                }.ignoresSafeArea()
            }
        }
        .statusBarHidden()
        .persistentSystemOverlays(.hidden)
        .sheet(isPresented:$sharing) { ExportArtwork(art:session.art) }
        .sheet(isPresented:$insertingText) { InsertLettering(session:session) }
        .photosPicker(isPresented:$insertPhoto,selection:$item,matching:.images)
        .onChange(of:item) { _, photo in
            guard let photo else { return }
            Task {
                defer { item = nil }
                do {
                    if let bytes = try await photo.loadTransferable(type:Data.self) { session.insertPhoto(bytes) }
                } catch { session.tell("Photo import failed") }
            }
        }
        .task(id:session.noticeID) {
            guard !session.notice.isEmpty else { return }
            tip = session.notice
            do { try await Task.sleep(for:.seconds(1.2)) } catch { return }
            tip = ""
        }
    }

    private func tools(_ compact: Bool, width: CGFloat) -> some View {
        let side: CGFloat = compact ? min(44,(width-73)/9) : min(58,(width-146)/10)
        let iconSize: CGFloat = compact ? min(20,side*0.57) : 24
        return HStack(spacing:0) {
            Button("Gallery") {
                if session.tool == .transform { session.applyTransform() }
                if session.editingTone { session.applyTone() }
                done()
            }
            .font(.system(size:compact ? 14 : 18,weight:.medium))
            .frame(width:compact ? 61 : 94,height:44).accessibilityIdentifier("desk-gallery")
            studioIcon("wrench.fill","Actions",selected:session.panel == .actions,side:side) { session.toggle(.actions) }
            studioIcon("wand.and.stars","Adjustments",selected:session.editingTone || session.panel == .tones,side:side) { session.toggle(.tones) }
            studioIcon("lasso","Selection",selected:session.tool == .select,side:side) {
                if session.tool == .select { session.cancel() } else { session.choose(.select) }
            }
            studioIcon("cursorarrow","Transform",selected:session.tool == .transform,side:side) {
                if session.tool == .transform { session.applyTransform() } else { session.choose(.transform) }
            }
            Spacer(minLength:0)
            studioIcon("paintbrush.pointed.fill","Brush",selected:session.tool == .brush,side:side) { session.choose(.brush) }
            studioIcon("hand.point.up.left.fill","Smudge",selected:session.tool == .smudge,side:side) { session.choose(.smudge) }
            studioIcon("eraser.fill","Eraser",selected:session.tool == .eraser,side:side) { session.choose(.eraser) }
            studioIcon("square.2.layers.3d.fill","Layers",selected:session.panel == .layers,side:side) { session.toggle(.layers) }
            ColorDropSwatch(session:session,target:dropTarget,iconSize:iconSize,side:side,barHeight:barHeight)
        }
        .buttonStyle(.plain)
        .font(.system(size:iconSize,weight:.semibold))
        .padding(.horizontal,5)
        .frame(height:barHeight)
        .background(Color(white:0.106).ignoresSafeArea(edges:.top))
    }

    private func studioIcon(_ symbol: String, _ name: String, selected: Bool, side: CGFloat,
                            tap: @escaping () -> Void) -> some View {
        Button(action:tap) {
            Image(systemName:symbol).foregroundStyle(selected ? Color.blue : Color(white:0.91))
                .frame(width:side,height:44).contentShape(Rectangle())
        }
        .accessibilityLabel(name).accessibilityIdentifier("desk-"+name.lowercased())
    }

    private func supportsFloatingColors(_ width: CGFloat, _ height: CGFloat) -> Bool {
        UIDevice.current.userInterfaceIdiom == .pad && width >= 680 && height >= 520
    }

    private func panels(_ panel: StudioPanel, width: CGFloat, height: CGFloat) -> some View {
        let leading = panel == .actions || panel == .tones || panel == .quick
        let tablet = supportsFloatingColors(width, height)
        let movable = tablet && panel == .colors
        let detached = movable && palettePosition != nil
        let palette = PaletteLayout(area: CGSize(width: width, height: height))
        let frame = palette.frame(at: palettePosition, drag: paletteOffset)
        let w = min(width - 18, panel == .library ? (tablet ? 420 : 402) : 338)
        let limit: CGFloat = switch panel {
        case .layers: tablet ? 482 : 425
        case .colors: 518
        case .library: tablet ? 716 : 588
        case .actions: 468
        case .tones: 320
        case .quick: 285
        }
        let inspector = VStack(spacing: 0) {
            if movable { paletteHandle(palette) }
            switch panel {
            case .actions:
                StudioActions(session:session,onShare:{ sharing = true },onPhoto:{ insertPhoto = true },onText:{ insertingText = true })
            case .tones: StudioToneList(session:session)
            case .library: StudioBrushes(session:session)
            case .layers: StudioLayers(session:session)
            case .colors: StudioColors(session:session, floating:detached)
            case .quick: StudioShortcuts(session:session)
            }
        }
        .frame(width: movable ? frame.width : w,
               height: movable ? frame.height : max(1, min(limit, height - 16)), alignment: .top)
        .background(.ultraThinMaterial)
        .background(Color(white: 0.115).opacity(0.84))
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .overlay {
            RoundedRectangle(cornerRadius: 16).stroke(.white.opacity(0.12), lineWidth: 0.6)
                .allowsHitTesting(false)
        }
        .shadow(color: .black.opacity(0.4), radius: 18, y: 5)
        return Group {
            if movable {
                inspector.position(x: frame.midX, y: frame.midY)
            } else {
                inspector.padding(8)
                    .frame(maxWidth: .infinity, maxHeight: .infinity,
                           alignment: leading ? .topLeading : .topTrailing)
            }
        }
    }

    private func paletteHandle(_ layout: PaletteLayout) -> some View {
        ZStack {
            Capsule().fill(.secondary).frame(width: 47, height: 5)
                .frame(width: 112, height: 28).contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance: 3, coordinateSpace: .named("paintingDesk"))
                    .updating($paletteOffset) { value, state, _ in state = value.translation }
                    .onEnded { value in
                        palettePosition = layout.moved(from: palettePosition, by: value.translation)
                    })
                .onTapGesture(count: 2) { palettePosition = nil }
                .accessibilityElement()
                .accessibilityLabel("Move color panel")
                .accessibilityIdentifier("palette-grip")
                .accessibilityValue(palettePosition == nil ? "Docked" : "Floating")
                .accessibilityHint("Drag to float the colors over your painting. Double-tap to dock.")
                .accessibilityAction(named: "Move left") { palettePosition = CGPoint(x: 0.04, y: 0.3) }
                .accessibilityAction(named: "Move right") { palettePosition = CGPoint(x: 0.96, y: 0.3) }
                .accessibilityAction(named: "Dock") { palettePosition = nil }
            if palettePosition != nil {
                Button { palettePosition = nil } label: {
                    Image(systemName: "arrow.up.right.square")
                        .frame(width: 42, height: 28).contentShape(Rectangle())
                }
                .buttonStyle(.plain).foregroundStyle(.secondary)
                .accessibilityLabel("Dock colors").accessibilityIdentifier("palette-dock")
                .frame(maxWidth: .infinity, alignment: .trailing)
            }
        }
        .frame(height: 28)
    }

    private func toneSlider(_ text: String, _ value: Binding<Double>, _ range: ClosedRange<Double>) -> some View {
        HStack {
            Text(text).frame(width:96,alignment:.leading)
            Slider(value:value,in:range).accessibilityLabel(text).accessibilityIdentifier("studio-slider-"+text)
            Text(value.wrappedValue.formatted(.number.precision(.fractionLength(2))))
                .monospacedDigit().frame(width:46,alignment:.trailing)
        }
    }

    private var transformBar: some View {
        VStack(spacing:10) {
            if session.tool == .transform {
                toneSlider("Size",$session.pose.scale,0.05...3)
                toneSlider("Rotate",$session.pose.angle,-180...180)
                HStack {
                    Button("Cancel") { session.cancel() }
                    Spacer()
                    Button("Flip H") { session.pose.flipX.toggle() }
                    Button("Flip V") { session.pose.flipY.toggle() }
                    Spacer()
                    Button("Apply") { session.applyTransform() }
                }
            } else {
                Text(session.selection == nil ? "Drag a rectangle to select" : "Rectangle")
                HStack {
                    Button("Cancel") { session.cancel() }
                    Spacer()
                    Group {
                        Button("Copy") { session.selectionAction(copy:true) }
                        Button("Clear") { session.selectionAction(copy:false) }
                        Button("Transform") { session.choose(.transform) }
                    }.disabled(session.selection == nil)
                }
            }
        }.font(.subheadline).modifier(DeskTray())
    }
}

private struct DeskTray: ViewModifier {
    func body(content: Content) -> some View {
        content.padding(15).frame(maxWidth:520)
            .background(Color(white:0.12).opacity(0.97),in:RoundedRectangle(cornerRadius:16))
            .shadow(radius:9).padding(12)
    }
}

private struct StudioRail: View {
    @Bindable var session: CanvasSession
    var height: CGFloat

    var body: some View {
        VStack(spacing:0) {
            RailSlider(value:$session.tools.width,name:"Size",notify:session.tell)
            Button {
                if session.panel != .quick { session.choose(.sample) }
            } label: {
                RoundedRectangle(cornerRadius:4).stroke(session.tool == .sample ? Color.blue : Color.gray,lineWidth:2)
                    .frame(width:15,height:15).frame(width:40,height:42).contentShape(Rectangle())
            }
            .accessibilityLabel("Eyedropper").accessibilityIdentifier("rail-sample")
            .simultaneousGesture(LongPressGesture(minimumDuration:0.52).onEnded { _ in session.toggle(.quick) })
            RailSlider(value:$session.tools.flow,name:"Opacity",notify:session.tell)
            Button { session.undo() } label: { Image(systemName:"arrow.uturn.backward").frame(width:40,height:38) }
                .accessibilityLabel("Undo").accessibilityIdentifier("rail-undo").disabled(!session.history.canUndo)
            Button { session.redo() } label: { Image(systemName:"arrow.uturn.forward").frame(width:40,height:38) }
                .accessibilityLabel("Redo").accessibilityIdentifier("rail-redo").disabled(!session.history.canRedo)
        }
        .frame(width:40,height:max(205,height))
        .foregroundStyle(Color(white:0.82))
        .buttonStyle(.plain)
        .background(.black.opacity(0.65),in:RoundedRectangle(cornerRadius:10))
        .padding(.horizontal,2)
    }
}

private struct RailSlider: View {
    @Binding var value: Double
    let name: String
    var notify: (String) -> Void

    private func set(_ amount: Double) {
        value = min(1,max(0.01,amount))
        notify("\(name) \(Int((value*100).rounded()))%")
    }

    var body: some View {
        GeometryReader { geo in
            let length = max(1,geo.size.height-20)
            RoundedRectangle(cornerRadius:7)
                .fill(Color(white:0.34))
                .overlay(alignment:.top) {
                    Capsule().fill(.white.opacity(0.82))
                        .frame(height:5).padding(.horizontal,4)
                        .offset(y:8+length*(1-value))
                }
                .contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance:0).onChanged { drag in
                    set(1-(drag.location.y-10)/length)
                })
        }
        .padding(5)
        .accessibilityElement().accessibilityLabel(name).accessibilityValue("\(Int(value*100))%")
        .accessibilityAdjustableAction { direction in set(value + (direction == .increment ? 0.05 : -0.05)) }
    }
}
