import SwiftUI

struct PanelHead: View {
    let title: String
    var body: some View {
        Text(title).font(.title3.bold()).lineLimit(1)
            .frame(maxWidth:.infinity,alignment:.leading)
            .padding(.leading,16).frame(height:51)
    }
}

private struct LayerThumbnail: View, Equatable {
    let layer: PaintLayer
    let art: Artwork

    static func == (left: Self, right: Self) -> Bool {
        left.art.width == right.art.width && left.art.height == right.art.height
            && left.layer.samePixels(as:right.layer)
    }

    var body: some View {
        let scale = 120 / max(art.size.width,art.size.height)
        Image(uiImage:PaintRenderer.layer(layer,in:art,scale:scale))
            .resizable().scaledToFit().frame(width:58,height:48)
            .background(.black.opacity(0.2),in:RoundedRectangle(cornerRadius:4))
    }
}

struct StudioLayers: View {
    let session: CanvasSession
    @State private var options: UUID?
    @State private var editingOpacity = false
    @State private var renaming = false
    @State private var title = ""

    var body: some View {
        VStack(spacing:0) {
            HStack {
                PanelHead(title:"Layers")
                Button {
                    session.addLayer()
                    options = nil
                } label: { Image(systemName:"plus").font(.title2).frame(width:46,height:46) }
                .foregroundStyle(.white).accessibilityLabel("Add layer").accessibilityIdentifier("layer-add")
            }
            Divider()
            ScrollView {
                VStack(spacing:4) {
                    ForEach(Array(session.art.layers.reversed())) { layer in
                        row(layer)
                            .dropDestination(for:String.self,isEnabled:true) { values,_ in
                                guard let raw = values.first,let source = UUID(uuidString:raw) else { return }
                                options = nil
                                withAnimation(.snappy) { session.moveLayer(source,onto:layer.id) }
                            }
                        if options == layer.id, layer.id == session.art.selected { properties(layer) }
                    }
                    background
                }
                .padding(6)
            }
        }
        .onChange(of:session.art.selected) { _, selected in
            if options != selected { options = nil }
            editingOpacity = false
        }
        .alert("Layer name",isPresented:$renaming) {
            TextField("Name",text:$title)
            Button("Cancel",role:.cancel) {}
            Button("Rename") {
                let name = title.trimmingCharacters(in:.whitespacesAndNewlines)
                if !name.isEmpty { session.edit("Rename layer") { $0.active.name = name } }
            }
        }
    }

    private var background: some View {
        HStack {
            RoundedRectangle(cornerRadius:4).fill(session.art.paper?.color ?? .clear)
                .frame(width:58,height:48)
                .overlay(RoundedRectangle(cornerRadius:4).stroke(.gray,lineWidth:1))
            Text("Background color").font(.subheadline.weight(.medium))
            Spacer()
            Menu {
                Button("White") { session.edit("Background") { $0.paper = Pigment(0xffffff) } }
                Button("Current color") { session.edit("Background") { $0.paper = session.tools.color } }
                Button("Transparent") { session.edit("Background") { $0.paper = nil } }
            } label: { Image(systemName:"paintpalette").frame(width:31,height:44) }.accessibilityLabel("Background color")
            Button {
                let next = session.art.paper == nil ? Pigment(0xffffff) : nil
                session.edit("Background") { $0.paper = next }
            } label: {
                Image(systemName:session.art.paper == nil ? "square" : "checkmark.square")
                    .frame(width:30,height:44)
            }
            .accessibilityLabel("Show background")
            .accessibilityValue(session.art.paper == nil ? "Transparent" : "Visible")
            .accessibilityIdentifier("layer-background")
        }
        .padding(7)
        .background(.white.opacity(0.06),in:RoundedRectangle(cornerRadius:8))
        .buttonStyle(.plain)
        .foregroundStyle(.white)
    }

    private func describe(_ layer: PaintLayer) -> String {
        let rows = session.art.layers
        let position = (rows.firstIndex { $0.id == layer.id } ?? 0) + 1
        var details = ["\(position) of \(rows.count)",layer.mode.rawValue.capitalized,
                       "\(Int((layer.opacity * 100).rounded()))%"]
        if !layer.visible { details.append("Hidden") }
        if layer.locked { details.append("Locked") }
        return details.joined(separator:", ")
    }

    private func row(_ layer: PaintLayer) -> some View {
        let active = layer.id == session.art.selected
        let selection = Button {
                if active { showOptions(layer) }
                else { session.select(layer.id); options = nil }
            } label: {
                HStack(spacing:10) {
                    LayerThumbnail(layer:layer,art:session.art).equatable()
                    if layer.locked { Image(systemName:"lock.fill").font(.caption) }
                    Text(layer.name).lineLimit(1).font(.subheadline.weight(.medium))
                    Spacer(minLength:0)
                }.contentShape(Rectangle())
            }
            .accessibilityLabel(layer.name).accessibilityIdentifier("layer-"+layer.name)
            .accessibilityValue(describe(layer))
            .accessibilityAddTraits(active ? .isSelected : [])
        return HStack(spacing:3) {
            if layer.locked { selection }
            else { selection.draggable(layer.id.uuidString) }
            Button { showOptions(layer) } label: {
                Text(String(layer.mode.rawValue.prefix(1)).uppercased()).font(.callout)
                    .frame(width:31,height:42)
            }
            .accessibilityLabel("Blending and options").accessibilityIdentifier("options-"+layer.name)
            Button {
                session.edit("Layer visibility") { art in
                    if let row = art.layers.firstIndex(where: { $0.id == layer.id }) { art.layers[row].visible.toggle() }
                }
            } label: {
                Image(systemName:layer.visible ? "checkmark.square" : "square").frame(width:30,height:44)
            }
            .accessibilityLabel(layer.visible ? "Hide layer" : "Show layer")
            .accessibilityIdentifier("visibility-"+layer.name)
        }
        .padding(7)
        .buttonStyle(.plain)
        .foregroundStyle(.white)
        .background(active ? Color.blue : Color.white.opacity(0.09),in:RoundedRectangle(cornerRadius:8))
    }

    private func showOptions(_ layer: PaintLayer) {
        session.select(layer.id)
        editingOpacity = false
        options = options == layer.id ? nil : layer.id
    }

    private func properties(_ layer: PaintLayer) -> some View {
        let opacity = Binding<Double>(
            get: { session.previewArt.active.opacity },
            set: { value in
                session.previewOpacity(value,layer:layer.id)
                if !editingOpacity { session.commitOpacity(layer.id) }
            }
        )
        return VStack(spacing:10) {
            HStack {
                Text("Opacity")
                Slider(value:opacity,in:0...1,onEditingChanged: { moving in
                    editingOpacity = moving
                    if !moving { session.commitOpacity(layer.id) }
                })
                .disabled(layer.locked)
                .accessibilityLabel("Layer opacity").accessibilityIdentifier("layer-opacity")
                Text("\(Int((opacity.wrappedValue*100).rounded()))%").monospacedDigit()
                    .frame(width:43,alignment:.trailing)
            }
            HStack {
                Picker("Blend",selection:Binding(get:{layer.mode},set:{ mode in
                    session.edit("Blend mode") { $0.active.mode = mode }
                })) {
                    ForEach(LayerBlend.allCases,id:\.self) { mode in Text(mode.rawValue.capitalized).tag(mode) }
                }.disabled(layer.locked).accessibilityIdentifier("layer-blend")
                Spacer()
                Button(layer.locked ? "Unlock" : "Lock") { session.edit("Layer lock") { $0.active.locked.toggle() } }
                Spacer()
                Button("Rename") { title = layer.name; renaming = true }.disabled(layer.locked)
            }
            HStack {
                Button("Duplicate") { session.edit("Duplicate layer") { $0.duplicateLayer() }; options = nil }
                    .disabled(session.art.layers.count >= session.art.layerLimit)
                Spacer()
                Button("Merge down") { session.mergeDown(); options = nil }
                    .disabled(session.art.index == 0 || !layer.editable)
                Spacer()
                Button("Clear") { session.edit("Clear layer") { $0.active.replace() } }
                    .disabled(!layer.editable)
            }
            HStack {
                Button("Move up") { session.edit("Move layer") { $0.moveLayer(by:1) } }
                    .disabled(layer.locked || session.art.index == session.art.layers.count-1)
                Spacer()
                Button("Move down") { session.edit("Move layer") { $0.moveLayer(by:-1) } }
                    .disabled(layer.locked || session.art.index == 0)
                Spacer()
                Button("Delete",role:.destructive) { session.edit("Delete layer") { $0.removeLayer() }; options = nil }
                    .disabled(layer.locked || session.art.layers.count < 2)
            }
        }
        .font(.footnote.weight(.medium))
        .padding(10)
        .background(.black.opacity(0.2),in:RoundedRectangle(cornerRadius:9))
    }
}

struct StudioBrushes: View {
    @Bindable var session: CanvasSession
    @State private var family = ""
    @State private var tuning = false
    @State private var applied = false
    private var tablet: Bool { UIDevice.current.userInterfaceIdiom == .pad }
    private let families = ["All tips", "My brushes", "Sketching", "Inking", "Painting", "Spraypaints"]

    var body: some View {
        VStack(spacing:0) {
            HStack(spacing: 6) {
                PanelHead(title:"Brush Library")
                Button { tuning = true } label: {
                    Label("Studio", systemImage: "slider.horizontal.3")
                        .font(.subheadline.weight(.semibold))
                        .frame(minHeight: 44).padding(.horizontal, 13)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel("Open Brush Studio").accessibilityIdentifier("brush-open-studio")
            }
            Divider()
            HStack(alignment:.top,spacing:0) {
                navigation
                tips
            }
        }
        .onAppear { family = tablet ? "All tips" : session.tools.nib.family }
        // Vertical strokes belong to the pad. A draggable sheet could
        // intercept them as an interactive dismissal on compact screens.
        .fullScreenCover(isPresented: $tuning, onDismiss: {
            if applied { session.panel = nil }
            applied = false
        }) {
            BrushStudio(source: session) { applied = true }
        }
    }

    private var navigation: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 4) {
                ForEach(families, id: \.self) { group in
                    if group == "Sketching" { Divider().padding(.vertical, 4) }
                    Button { family = group } label: {
                        HStack(spacing: 6) {
                            Image(systemName: groupIcon(group)).frame(width: 19)
                            Text(group).font(.footnote.weight(.semibold))
                                .lineLimit(1).minimumScaleFactor(0.8)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.vertical, 11).padding(.horizontal, 8)
                        .background(family == group ? Color.blue : .clear, in: RoundedRectangle(cornerRadius: 7))
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("brush-group-" + group)
                    .accessibilityAddTraits(family == group ? .isSelected : [])
                }
            }
            .padding(.vertical, 9).padding(.horizontal, 5)
        }
        .scrollBounceBehavior(.basedOnSize)
        .frame(width: 132)
        .background(.black.opacity(0.16))
    }

    private var tips: some View {
        ScrollView {
            if family == "My brushes" {
                SavedBrushList(session: session).padding(7)
            } else {
                LazyVStack(spacing: 4) {
                    ForEach(Nib.allCases.filter { family == "All tips" || $0.family == family }, id: \.self) { nib in
                        tip(nib)
                    }
                    Divider().padding(.vertical, 6)
                    VStack(alignment: .leading) {
                        Text("Stabilization").font(.subheadline.weight(.semibold))
                        Slider(value: $session.tools.smoothing, in: 0...1, onEditingChanged: { active in
                            if !active { session.save() }
                        })
                        .accessibilityLabel("Stabilization").accessibilityIdentifier("stabilization")
                        HStack {
                            Text("Streamline")
                            Spacer()
                            Text("\(Int(session.tools.smoothing * 100))%")
                        }.font(.caption).foregroundStyle(.secondary)
                    }.padding(8)
                }.padding(7)
            }
        }.id(family)
    }

    private func tip(_ nib: Nib) -> some View {
        let active = session.tools.nib == nib
        return Button { session.brush(nib) } label: {
            VStack(alignment: .leading, spacing: 1) {
                Text(nib.rawValue).font(.footnote.bold())
                Image(uiImage: preview(nib)).resizable().scaledToFit().frame(height: tablet ? 50 : 60)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 9).padding(.vertical, tablet ? 6 : 9)
            .background(active ? Color.blue : Color.white.opacity(0.045), in: RoundedRectangle(cornerRadius: 8))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(nib.rawValue).accessibilityIdentifier("brush-" + nib.rawValue)
        .accessibilityAddTraits(active ? .isSelected : [])
    }

    private func groupIcon(_ group: String) -> String {
        switch group {
        case "All tips": "paintbrushes"
        case "My brushes": "star.fill"
        case "Sketching": "pencil"
        case "Inking": "pencil.tip"
        case "Painting": "paintbrush.fill"
        default: "sparkles"
        }
    }

    private func preview(_ nib: Nib) -> UIImage {
        var pts = [InkPoint]()
        for n in 0...90 {
            let t = Double(n)/90
            let force = 0.18+sin(t * .pi)*0.98
            pts.append(InkPoint(x:21+174*t,y:31+11*sin(5.8*t)-3*t,force:force))
        }
        let stroke = InkStroke(nib:nib,color:Pigment(0xffffff),diameter:6+nib.width*40,flow:1,
                               erase:false,points:pts,seed:1423)
        return PaintRenderer.image(CGSize(width:216,height:65),scale:2) { ctx in PaintRenderer.draw(stroke,in:ctx) }
    }
}


private enum SwatchMode: String, CaseIterable {
    case disc = "Disc"
    case classic = "Classic"
    case harmony = "Harmony"
    case value = "Value"
    case palettes = "Palettes"
    var icon: String {
        switch self {
        case .disc: "circle.circle"
        case .classic: "slider.horizontal.3"
        case .harmony: "circle.hexagongrid"
        case .value: "dial.low"
        case .palettes: "square.grid.3x3.fill"
        }
    }
}

struct StudioColors: View {
    @Bindable var session: CanvasSession
    var floating = false
    @State private var hue = 0.0
    @State private var saturation = 0.0
    @State private var brightness = 0.0
    @State private var mode = SwatchMode.disc
    @State private var editingCode = false

    private let pigmentSets: [(String,[Int])] = [
        ("Coast",[0x132541,0x1D4774,0x008375,0x16ADAF,0x76DFCE,0xBAEEED,0xFFFAE6,0xFBD384,0xFF924F,0xFF4B3E,
                  0x0E101B,0x3A264B,0x781E5E,0xB83465,0xEC529C,0xF68B92,0xFFC6A2,0xC5C158,0x5B8B62,0x1F4243]),
        ("Midnight",[0x141225,0x202578,0x2745BF,0x472F8F,0x9B3B8B,0xFC4364,0xFF7645,0xEAB851,0xFFE5AB,0xFAF9EE,
                     0x01030C,0x102751,0x16468A,0x0077D5,0x017CB1,0x0EAFB7,0x18CEB1,0x79E4C9,0x8DF0FF,0xDCE5FE]),
        ("Graphite",[0x000000,0x1C1C20,0x39393D,0x54545A,0x777779,0x96969A,0xADAEB1,0xC6C6C8,0xE8E8EB,0xFFFFFF])
    ]
    private var harmony: Binding<HarmonyScheme> {
        Binding(get: { HarmonyScheme(rawValue: session.tools.harmonyScheme ?? "") ?? .complementary },
                set: { selection in
                    session.tools.harmonyScheme = selection.rawValue
                    session.save()
                })
    }

    var body: some View {
        VStack(spacing:0) {
            HStack {
                PanelHead(title:mode == .palettes ? "Palettes" : "Colors")
                Button {
                    session.tools.remember(session.tools.color)
                    session.save()
                    session.choose(.drop)
                } label: { Image(systemName:"drop.fill").frame(width:36,height:40) }
                .accessibilityLabel("Color drop").accessibilityIdentifier("color-drop")
                RoundedRectangle(cornerRadius:5).fill(session.tools.color.color)
                    .frame(width:49,height:26).overlay(RoundedRectangle(cornerRadius:5).stroke(.gray,lineWidth:0.5))
                Button("Done") { session.tools.remember(session.tools.color); session.save(); session.panel = nil }
                    .padding(.trailing,14).accessibilityIdentifier("color-done")
            }
            Divider()
            if !floating { thresholdRow }
            ScrollView {
                VStack(spacing:12) {
                    switch mode {
                    case .disc:
                        StudioDisc(hue: $hue, saturation: $saturation, brightness: $brightness)
                    case .classic:
                        square.frame(height:211).clipShape(RoundedRectangle(cornerRadius:7))
                        Slider(value: $hue, in: 0...1).accessibilityLabel("Hue")
                        Slider(value: $saturation, in: 0...1).accessibilityLabel("Saturation")
                        Slider(value: $brightness, in: 0...1).accessibilityLabel("Brightness")
                    case .harmony:
                        HarmonyWheel(hue: $hue, saturation: $saturation, brightness: $brightness,
                                     scheme: harmony, palette: session.tools.custom) { shades in
                            for pigment in shades { session.tools.keepColor(pigment) }
                            session.save()
                        }
                    case .value: values
                    case .palettes:
                        HStack {
                            Text("My colors").font(.headline)
                            Spacer()
                            Button {
                                session.tools.keepColor(session.tools.color)
                                session.save()
                            } label: { Image(systemName:"plus").frame(width:36,height:32) }
                            .accessibilityLabel("Save current color").accessibilityIdentifier("save-swatch")
                        }
                        if !session.tools.custom.isEmpty { swatches(session.tools.custom, editable: true) }
                    }
                    if !floating && mode != .palettes && !session.tools.recent.isEmpty {
                        swatches(session.tools.recent)
                    }
                    ForEach(0..<(mode == .palettes ? pigmentSets.count : (floating ? 0 : 1)),id:\.self) { index in
                        Text(pigmentSets[index].0).font(.subheadline.bold()).frame(maxWidth:.infinity,alignment:.leading)
                        swatches(pigmentSets[index].1.map(Pigment.init))
                    }
                }.padding(14)
            }
            Divider()
            HStack {
                ForEach(SwatchMode.allCases,id:\.self) { item in
                    Button {
                        mode = item
                        session.tools.lastColorTab = item.rawValue
                        session.save()
                    } label: {
                        VStack(spacing:4) {
                            Image(systemName:item.icon)
                            Text(item.rawValue).font(.caption2).lineLimit(1).minimumScaleFactor(0.76)
                        }
                        .frame(maxWidth:.infinity,minHeight:48)
                        .foregroundStyle(mode == item ? Color.blue : .secondary)
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("color-" + item.rawValue)
                    .accessibilityAddTraits(mode == item ? .isSelected : [])
                }
            }.padding(.horizontal,10)
        }
        .onAppear {
            load(session.tools.color)
            mode = SwatchMode(rawValue: session.tools.lastColorTab ?? "") ?? .disc
        }
        .sheet(isPresented: $editingCode) {
            HexColorEntry(current: session.tools.color) { pigment in
                session.tools.remember(pigment)
                load(pigment)
                session.save()
            }
        }
        .onChange(of:hue) { _,_ in refresh() }
        .onChange(of:saturation) { _,_ in refresh() }
        .onChange(of:brightness) { _,_ in refresh() }
    }

    private func load(_ p: Pigment) {
        let hsv = p.hsv
        if hsv.s > 0 { hue = hsv.h }
        saturation = hsv.s
        brightness = hsv.v
    }

    private func refresh() {
        session.tools.color = Pigment(hue:hue,saturation:saturation,value:brightness)
    }

    private var thresholdRow: some View {
        let percent = Int((Double(session.tools.dropTolerance) * 100 / 255).rounded())
        return HStack(spacing: 8) {
            Text("Fill threshold").font(.caption.weight(.medium))
            Slider(value: Binding(get: { Double(session.tools.dropTolerance) }, set: { value in
                session.tools.dropTolerance = Int(value.rounded())
            }), in: 0...255, step: 1, onEditingChanged: { active in
                if !active { session.save() }
            })
            .accessibilityLabel("Fill threshold").accessibilityIdentifier("fill-threshold")
            Menu {
                ForEach([0, 5, 10, 20, 30, 50, 75, 100], id: \.self) { choice in
                    Button {
                        session.tools.dropTolerance = Int((Double(choice) * 255 / 100).rounded())
                        session.save()
                    } label: {
                        if choice == percent {
                            Label("\(choice)%", systemImage: "checkmark")
                        } else {
                            Text(verbatim: "\(choice)%")
                        }
                    }
                }
            } label: {
                HStack(spacing: 3) {
                    Text(verbatim: "\(percent)%").font(.caption.monospacedDigit())
                    Image(systemName: "chevron.down").font(.system(size: 9, weight: .bold))
                }
                .frame(width: 52, height: 35, alignment: .trailing).contentShape(Rectangle())
            }
            .accessibilityLabel("Fill threshold \(percent)%")
            .accessibilityIdentifier("fill-threshold-presets")
        }
        .padding(.horizontal, 14).padding(.vertical, 3)
    }

    private var square: some View {
        GeometryReader { geo in
            ZStack(alignment:.topLeading) {
                LinearGradient(colors:[.white,Color(hue:hue,saturation:1,brightness:1)],startPoint:.leading,endPoint:.trailing)
                LinearGradient(colors:[.clear,.black],startPoint:.top,endPoint:.bottom)
                Circle().stroke(.white,lineWidth:2.5).frame(width:18,height:18).shadow(radius:1)
                    .position(x:saturation*geo.size.width,y:(1-brightness)*geo.size.height)
            }
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance:0).onChanged { g in
                saturation = min(1,max(0,g.location.x/geo.size.width))
                brightness = 1-min(1,max(0,g.location.y/geo.size.height))
            })
        }
    }

    private var values: some View {
        VStack(alignment:.leading) {
            Text("Hue").font(.caption)
            Slider(value:$hue,in:0...1).accessibilityLabel("Hue")
            Text("Saturation").font(.caption)
            Slider(value:$saturation,in:0...1).accessibilityLabel("Saturation")
            Text("Brightness").font(.caption)
            Slider(value:$brightness,in:0...1).accessibilityLabel("Brightness")
            HStack {
                Text("Hexadecimal")
                Spacer()
                Text("#"+session.tools.color.hex).font(.body.monospaced()).textSelection(.enabled)
                    .accessibilityIdentifier("color-hex")
                Button { editingCode = true } label: {
                    Image(systemName: "pencil.line").frame(width: 40,height: 40)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Edit hexadecimal color")
                .accessibilityIdentifier("hex-edit")
            }.padding(.vertical, 4)
            Divider()
            channel("Red", \.red, .red)
            channel("Green", \.green, .green)
            channel("Blue", \.blue, .blue)
        }
    }

    private func channel(_ label: String, _ path: WritableKeyPath<Pigment, Double>, _ tint: Color) -> some View {
        let value = Binding<Double>(get: {
            (session.tools.color[keyPath: path] * 255).rounded()
        }, set: { next in
            var pigment = session.tools.color
            pigment[keyPath: path] = next.rounded() / 255
            session.tools.color = pigment
            load(pigment)
        })
        return HStack(spacing: 9) {
            Text(label).font(.caption).frame(width: 41, alignment: .leading)
            Slider(value: value, in: 0...255, step: 1)
                .tint(tint).accessibilityLabel(label).accessibilityIdentifier("channel-" + label)
            Text(String(Int(value.wrappedValue))).font(.caption.monospacedDigit())
                .frame(width: 26, alignment: .trailing)
        }
    }

    private func swatches(_ values: [Pigment], editable: Bool = false) -> some View {
        LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:2),count:10),spacing:2) {
            ForEach(Array(values.enumerated()),id:\.offset) { _, pigment in
                let tile = Button {
                    session.tools.color = pigment
                    load(pigment)
                } label: {
                    RoundedRectangle(cornerRadius:3).fill(pigment.color).frame(height:25)
                        .overlay { if session.tools.color.hex == pigment.hex { Circle().stroke(.white,lineWidth:2).frame(width:15,height:15) } }
                }
                .buttonStyle(.plain).accessibilityLabel("#"+pigment.hex)
                .accessibilityIdentifier((editable ? "custom-swatch-" : "swatch-") + pigment.hex)
                if editable {
                    tile.contextMenu {
                        Button("Remove swatch", role: .destructive) {
                            session.tools.removeColor(pigment)
                            session.save()
                        }
                    }
                } else { tile }
            }
        }
    }
}
