import SwiftUI

struct AnnotationMark: Codable, Hashable, Sendable, Identifiable {
    enum Kind: String, Codable, Hashable, CaseIterable, Identifiable, Sendable {
        case pen = "Pen", pencil = "Pencil", marker = "Highlighter", rectangle = "Rectangle", oval = "Ellipse", arrow = "Arrow"
        case text = "Text", sticker = "Sticker", signature = "Signature", loupe = "Loupe"
        var id: Self { self }
        var symbol: String {
            switch self {
            case .pen: "pencil.tip"
            case .pencil: "pencil"
            case .marker: "highlighter"
            case .rectangle: "rectangle"
            case .oval: "oval"
            case .arrow: "arrow.up.right"
            case .text: "textformat"
            case .sticker: "face.smiling"
            case .signature: "signature"
            case .loupe: "plus.magnifyingglass"
            }
        }
    }
    struct Point: Codable, Hashable, Sendable {
        let x, y: Double
        init(_ point: CGPoint, in size: CGSize) {
            x = max(0, min(1, point.x / max(1, size.width)))
            y = max(0, min(1, point.y / max(1, size.height)))
        }
        func pixel(in size: CGSize) -> CGPoint { .init(x: x * size.width, y: y * size.height) }
    }
    var id = UUID()
    var kind: Kind
    var values: [Double]
    var text: String
    var thickness: Double
    var points: [Point]
    var picture: Data?
    var solid: Bool?
    var fill: [Double]?
    var fillInk: UIColor {
        guard let fill, fill.count == 4 else { return tint }
        return UIColor(red: fill[0], green: fill[1], blue: fill[2], alpha: fill[3])
    }
    var breaks: Set<Int>?
    var tint: UIColor {
        let opacity = values.count > 3 ? values[3] : 1
        return UIColor(red: values[0], green: values[1], blue: values[2], alpha: kind == .marker ? opacity * 0.36 : opacity)
    }
    var color: Color { Color(uiColor: tint) }

    func path(_ size: CGSize) -> Path {
        var result = Path()
        guard let start = points.first?.pixel(in: size), let end = points.last?.pixel(in: size) else { return result }
        let box = CGRect(origin: start, size: .init(width: end.x - start.x, height: end.y - start.y)).standardized
        switch kind {
        case .rectangle: result.addRect(box)
        case .oval: result.addEllipse(in: box)
        case .loupe:
            let radius = min(size.width * 0.4, max(size.width * 0.085, hypot(end.x - start.x, end.y - start.y)))
            result.addEllipse(in: CGRect(x: start.x - radius, y: start.y - radius, width: 2 * radius, height: 2 * radius))
        case .arrow:
            result.move(to: start)
            result.addLine(to: end)
            let angle = atan2(end.y - start.y, end.x - start.x)
            for delta in [-CGFloat.pi / 6, CGFloat.pi / 6] {
                let length = size.width * 0.05
                result.move(to: end)
                result.addLine(to: CGPoint(x: end.x - length * cos(angle + delta), y: end.y - length * sin(angle + delta)))
            }
        case .pen, .pencil, .marker, .signature:
            result.move(to: start)
            for (index,point) in points.enumerated().dropFirst() {
                if breaks?.contains(index) == true {result.move(to:point.pixel(in:size))}
                else if kind != .signature && points.count > 2 && index < points.count - 1 {
                    let here = point.pixel(in: size)
                    let next = points[index + 1].pixel(in: size)
                    result.addQuadCurve(to: CGPoint(x: (here.x + next.x) / 2, y: (here.y + next.y) / 2),
                                        control: here)
                } else { result.addLine(to: point.pixel(in: size)) }
            }
            if points.count < 2 { result.addLine(to: .init(x: start.x + 0.1, y: start.y + 0.1)) }
        case .text, .sticker: break
        }
        return result
    }

    func lineWidth(_ size: CGSize) -> Double { (kind == .marker ? 4 : 1) * (kind == .loupe ? 2 : thickness) * size.width / 390 }
    func magnifiedImageRect(_ size: CGSize) -> CGRect {
        let center = points.first?.pixel(in: size) ?? .zero
        let zoom = 1.25 + thickness / 4
        return CGRect(x: center.x * (1 - zoom), y: center.y * (1 - zoom),
                      width: size.width * zoom, height: size.height * zoom)
    }
    func textSize(_ size: CGSize) -> Double { (kind == .sticker ? 46 : 22) * size.width / 390 * max(1, thickness / 4) }

    static func render(_ marks: [Self], on image: UIImage) -> UIImage {
        guard !marks.isEmpty else { return image }
        let size = image.size
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: size, format: format).image { renderer in
            let context = renderer.cgContext
            image.draw(in: CGRect(origin: .zero, size: size))
            context.setLineJoin(.round)
            context.setLineCap(.round)
            for mark in marks {
                if let bytes=mark.picture,let bitmap=UIImage(data:bytes) {
                    bitmap.draw(in:mark.bounds(size))
                } else if mark.kind == .text || mark.kind == .sticker, let point = mark.points.last?.pixel(in: size) {
                    let attributes: [NSAttributedString.Key: Any] = [
                        .font: UIFont.systemFont(ofSize: mark.textSize(size), weight: .semibold), .foregroundColor: mark.tint
                    ]
                    let value = mark.text as NSString
                    let bounds = value.size(withAttributes: attributes)
                    value.draw(at: CGPoint(x: point.x - bounds.width / 2, y: point.y - bounds.height / 2), withAttributes: attributes)
                } else {
                    if mark.kind == .loupe {
                        context.saveGState()
                        context.addPath(mark.path(size).cgPath)
                        context.clip()
                        image.draw(in: mark.magnifiedImageRect(size))
                        context.restoreGState()
                    }
                    context.setLineWidth(mark.lineWidth(size))
                    context.setStrokeColor(mark.tint.cgColor)
                    if mark.solid == true {
                        context.setFillColor(mark.fillInk.cgColor)
                        context.addPath(mark.path(size).cgPath)
                        context.fillPath()
                    }
                    context.addPath(mark.path(size).cgPath)
                    context.strokePath()
                }
            }
        }
    }
}

struct MarkupScreen: View {
    typealias Mark=AnnotationMark
    @Environment(Library.self) private var library
    @Environment(\.dismiss) private var dismiss
    let image:UIImage
    let adjustment:Adjustment
    let initialDescription:String
    let save:([Mark],String)->Void
    @State private var marks:[Mark]=[]
    @State private var undo=[[Mark]]()
    @State private var redo=[[Mark]]()
    @State private var pending:Mark?
    @State private var active:UUID?
    @State private var moving:Mark?
    @State private var beforeDrag:[Mark]?
    @State private var draggingHandle=false
    @State private var base:UIImage?
    private struct InkProfile {
        var color: Color
        var width: Double
    }
    @State private var profiles: [Mark.Kind: InkProfile] = [
        .pen: InkProfile(color: .black, width: 2),
        .pencil: InkProfile(color: .black.opacity(0.67), width: 1),
        .marker: InkProfile(color: Color(red: 254.0/255, green: 208.0/255, blue: 48.0/255, opacity: 0.8), width: 2),
        .loupe: InkProfile(color: .black, width: 3)
    ]
    @State private var editingText: UUID?
    @State private var kind=Mark.Kind.pen
    @State private var color=Color.black
    @State private var pickingColor = false
    @State private var workingColor = Color.black
    @State private var thickness=2.0
    @State private var selecting=false
    @State private var erasing=false
    @State private var input=false
    @State private var text=""
    @State private var descriptionText=""
    @State private var descriptionSheet=false
    @State private var draft=""
    @State private var signature=false
    @State private var signatureShelf=false
    @State private var stickers=false
    @State private var options=false
    @State private var area=CGSize(width:390,height:390)
    @FocusState private var descFocus:Bool

    var body:some View {
        NavigationStack {
            ZStack(alignment:.bottom) {
                Color(uiColor:.systemBackground).ignoresSafeArea()
                if let base {
                    Image(uiImage:base).resizable().scaledToFit()
                        .overlay {drawing}
                        .clipped()
                        .frame(maxWidth:.infinity,maxHeight:.infinity)
                        .padding(.bottom,88)
                } else {
                    ProgressView().frame(maxWidth:.infinity,maxHeight:.infinity)
                }
                VStack(spacing:9) {
                    if let index=activeIndex {selectionBar(index)}
                    tools
                }.padding(.bottom,7)
            }
            .navigationTitle("Markup").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItemGroup(placement:.topBarLeading) {
                    Button(role:.cancel) {dismiss()}.accessibilityIdentifier("markup.cancel")
                    Button("Undo",systemImage:"arrow.uturn.backward") {
                        if let last=undo.popLast(){redo.append(marks);marks=last;active=nil}
                    }.disabled(undo.isEmpty).accessibilityIdentifier("markup.undo")
                    Button("Redo",systemImage:"arrow.uturn.forward") {
                        if let last=redo.popLast(){undo.append(marks);marks=last;active=nil}
                    }.disabled(redo.isEmpty).accessibilityIdentifier("markup.redo")
                }
                ToolbarItem(placement:.confirmationAction) {
                    Button(role:.confirm){save(marks,descriptionText);dismiss()}
                        .disabled(base == nil).accessibilityIdentifier("markup.save")
                }
            }
            .alert(editingText == nil ? "Add Text" : "Edit Text",isPresented:$input) {
                TextField("Text",text:$text)
                Button("Done"){
                    let trimmed=text.trimmingCharacters(in:.whitespacesAndNewlines)
                    guard !trimmed.isEmpty else { return }
                    let updated = String(trimmed.prefix(120))
                    if let editingText, let i = marks.firstIndex(where: { $0.id == editingText }) {
                        let prior = marks
                        marks[i].text = updated
                        remember(prior)
                    } else { place(.text, text: updated) }
                }
                Button("Cancel",role:.cancel){}
            }
            .sheet(isPresented: $pickingColor, onDismiss: { color = workingColor }) {
                MarkupPalette(choice: $workingColor)
                    .presentationDetents([.height(454), .large])
            }
            .sheet(isPresented:$descriptionSheet){descriptionEditor}
            .sheet(isPresented:$signature){SignatureDraft(commit:placeSignature).presentationDetents([.medium,.large])}
            .sheet(isPresented:$stickers) {
                StickerShelf(includeEmoji:true,select:{item in
                    if let item {place(.sticker,picture:item.png)}
                },symbol:{place(.sticker,text:$0)})
                .presentationDetents([.medium,.large])
            }
            .popover(isPresented:$options) { penOptions.presentationCompactAdaptation(.popover) }
            .task {
                guard base == nil else {return}
                descriptionText=initialDescription
                marks=adjustment.annotations
                var model=adjustment
                model.annotations=[]
                let work=model
                base=await Task.detached {PhotoRenderer.rendered(image,edit:work)}.value
            }
        }
    }
    private var activeIndex:Int? {marks.firstIndex {$0.id == active}}
    private var ink:[Double] {
        var r:CGFloat=0,g:CGFloat=0,b:CGFloat=0,a:CGFloat=1
        UIColor(color).getRed(&r,green:&g,blue:&b,alpha:&a)
        return [r,g,b,a]
    }
    private var inkDescription: String {
        let values = ink.map { Int((min(1, max(0, $0)) * 100).rounded()) }
        return "Red \(values[0])%, green \(values[1])%, blue \(values[2])%, opacity \(values[3])%"
    }
    private func remember(_ prior:[Mark]) {
        guard prior != marks else {return}
        undo.append(prior)
        if undo.count>50 {undo.removeFirst()}
        redo.removeAll()
    }
    private func choose(_ tool:Mark.Kind) {
        if !selecting && !erasing && kind == tool { options = true; return }
        profiles[kind] = InkProfile(color: color, width: thickness)
        kind = tool
        selecting = false
        erasing = false
        active = nil
        if let profile = profiles[tool] {
            color = profile.color
            thickness = profile.width
        }
    }
    private func insert(_ mark:Mark) {
        let prior=marks
        marks.append(mark)
        remember(prior)
        active=mark.id
        selecting=true
        erasing=false
    }
    private func place(_ tool:Mark.Kind,text:String="",picture:Data?=nil) {
        let center=CGPoint(x:area.width*0.5,y:area.height*0.5)
        insert(Mark(kind:tool,values:ink,text:text,thickness:4,points:[.init(center,in:area)],picture:picture))
    }
    private func placeSignature(_ strokes:[[CGPoint]]) {
        let all=strokes.flatMap{$0}
        guard let first=all.first else {return}
        let bounds=all.reduce(CGRect(origin:first,size:.zero)){$0.union(CGRect(origin:$1,size:.zero))}
        let scale=min(area.width*0.46/max(1,bounds.width),area.height*0.25/max(1,bounds.height))
        var line=[Mark.Point](),breaks=Set<Int>()
        for stroke in strokes {
            breaks.insert(line.count)
            for point in stroke {
                let mapped=CGPoint(x:area.width*0.35+(point.x-bounds.midX)*scale,
                                   y:area.height*0.62+(point.y-bounds.midY)*scale)
                line.append(.init(mapped,in:area))
            }
        }
        insert(Mark(kind:.signature,values:ink,text:"",thickness:1.9,points:line,breaks:breaks))
    }
    private func placeShape(_ shape:Mark.Kind) {
        let a=Mark.Point(CGPoint(x:area.width*0.40,y:area.height*0.4),in:area)
        let b=Mark.Point(CGPoint(x:area.width*0.60,y:area.height*0.6),in:area)
        if shape == .loupe {
            let center = Mark.Point(CGPoint(x: area.width * 0.50, y: area.height * 0.46), in: area)
            let edge = Mark.Point(CGPoint(x: area.width * 0.72, y: area.height * 0.46), in: area)
            insert(Mark(kind: shape, values: ink, text: "", thickness: 2, points: [center, edge]))
        } else {
            let filled = shape == .oval || shape == .rectangle
            insert(Mark(kind: shape, values: ink, text: "", thickness: 2, points: [a,b], solid: filled,
                        fill: filled ? [0.66, 0.68, 0.69, 1] : nil))
        }
    }
    private func instrument(_ tool: Mark.Kind, _ form: MarkupInstrument.Form) -> some View {
        let selected = !erasing && !selecting && tool == kind
        let display = tool == kind ? color : profiles[tool]?.color ?? .black
        return Button { choose(tool) } label: {
            Color.clear.overlay {
                MarkupInstrument(form: form, color: display, selected: selected)
            }
            .contentShape(Rectangle())
        }
        .accessibilityLabel(tool.rawValue)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private var tools: some View {
        HStack(spacing: 0) {
            instrument(.pen, .pen)
            instrument(.pencil, .pencil)
            instrument(.marker, .marker)
            Button {
                erasing = true
                selecting = false
                active = nil
            } label: {
                Color.clear.overlay {
                    MarkupInstrument(form: .eraser, color: .pink, selected: erasing)
                }
                .contentShape(Rectangle())
            }
            .accessibilityLabel("Eraser")
            .accessibilityAddTraits(erasing ? .isSelected : [])
            Button {
                erasing = false
                selecting = true
            } label: {
                Image(systemName: "lasso").font(.title3)
                    .foregroundStyle(selecting ? Color.accentColor : Color.secondary)
                    .frame(maxWidth: .infinity, minHeight: 52)
            }
            .accessibilityLabel("Select Mark")
            .accessibilityAddTraits(selecting ? .isSelected : [])
            Button { choose(.loupe) } label: {
                Image(systemName: "plus.magnifyingglass").font(.title3)
                    .foregroundStyle(kind == .loupe && !erasing && !selecting ? Color.accentColor : Color.secondary)
                    .frame(maxWidth: .infinity, minHeight: 52)
            }
            .accessibilityLabel("Loupe")
            Button {
                workingColor = color
                pickingColor = true
            } label: {
                MarkupSwatch(selection: color)
            }
            .accessibilityLabel("Color")
            .accessibilityValue(inkDescription)
            .accessibilityIdentifier("markup.color")
                .onChange(of:color) {_,_ in
                    if let i=activeIndex {
                        let prior=marks
                        if marks[i].solid == true { marks[i].fill = ink }
                        else { marks[i].values = ink }
                        remember(prior)
                    }
                }
            Menu {
                Button("Image Description",systemImage:"info.circle") {
                    draft=descriptionText
                    descriptionSheet=true
                }
                Button("Add Sticker",systemImage:"face.smiling"){stickers=true}
                Button("Add Text",systemImage:"textformat"){editingText=nil;text="";input=true}
                Button("Add Signature",systemImage:"signature") {
                    if library.state.savedSignatures?.isEmpty != false { signature = true }
                    else { signatureShelf = true }
                }
                Menu("Add Shape",systemImage:"square.on.circle") {
                    ForEach([Mark.Kind.rectangle,.oval,.arrow]) { shape in
                        Button(shape.rawValue,systemImage:shape.symbol){placeShape(shape)}
                    }
                }
                Button("Add Loupe",systemImage:"plus.magnifyingglass") {placeShape(.loupe)}
                Button("Tool Options",systemImage:"slider.horizontal.3"){options=true}
            } label:{
                Image(systemName:"plus").font(.headline)
                    .frame(width:30,height:30).background(.quaternary,in:.circle)
                    .frame(maxWidth:.infinity,minHeight:48)
            }
            .menuOrder(.fixed)
            .accessibilityLabel("Add").accessibilityIdentifier("markup.add")
            .popover(isPresented: $signatureShelf, arrowEdge: .bottom) {
                SignatureShelf(use: placeSignature)
            }
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 8)
        .frame(height: 89)
        .clipShape(.rect(cornerRadius: 34))
        .glassEffect(.regular, in: .rect(cornerRadius: 34))
        .padding(.horizontal, 18)
    }
    private var penOptions:some View {
        VStack(spacing:18) {
            Text(kind.rawValue).font(.headline)
            HStack {
                ForEach([1.0,2.0,4.0,7.0,10.0],id:\.self){width in
                    Button {thickness=width} label:{
                        Capsule().fill(color).frame(width:25,height:width).frame(width:35,height:34)
                            .background(width == thickness ? Color.accentColor.opacity(0.16):Color.clear,in:.circle)
                    }.accessibilityLabel("Width \(Int(width))")
                }
            }
            Slider(value:$thickness,in:1...12).accessibilityLabel(kind == .loupe ? "Magnification":"Stroke Width")
            Text("Tap the selected tool to change its width. Select a mark to move or resize it.")
                .font(.footnote).multilineTextAlignment(.center).foregroundStyle(.secondary)
        }.frame(width:220).padding()
    }
    private var descriptionEditor:some View {
        NavigationStack {
            VStack(spacing:20) {
                TextField("Add a description",text:$draft,axis:.vertical).lineLimit(4...10)
                    .focused($descFocus).accessibilityIdentifier("markup.description")
                Spacer()
                Text("VoiceOver reads this description when you reach the photo in OpenPhotos.")
                    .font(.footnote).foregroundStyle(.secondary)
            }.padding().navigationTitle("Image Description").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement:.cancellationAction){Button(role:.cancel){descriptionSheet=false}}
                ToolbarItem(placement:.confirmationAction){
                    Button(role:.confirm){descriptionText=draft;descriptionSheet=false}
                        .accessibilityIdentifier("markup.descriptionSave")
                }
            }.onAppear {descFocus=true}
        }.presentationDetents([.large])
    }
    private func selectionBar(_ i:Int)->some View {
        let selected=marks[i]
        return HStack(spacing:16) {
            if selected.kind == .text {
                Button("Edit Text", systemImage: "textformat") {
                    editingText = selected.id
                    text = selected.text
                    input = true
                }
                .accessibilityValue(selected.text)
                .accessibilityIdentifier("markup.editText")
            }
            if selected.kind == .rectangle || selected.kind == .oval {
                Button("Fill",systemImage:selected.solid == true ? "circle.fill":"circle") {
                    let prior=marks;marks[i].solid=selected.solid != true;remember(prior)
                }
            }
            Button("Smaller",systemImage:"minus.magnifyingglass") {resize(i,by:0.83)}
            Button("Larger",systemImage:"plus.magnifyingglass") {resize(i,by:1.19)}
            Button("Duplicate",systemImage:"plus.square.on.square") {
                var copy=selected.moving(by:CGSize(width:14,height:14),in:area)
                copy.id=UUID()
                insert(copy)
            }.accessibilityIdentifier("markup.duplicate")
            Button("Delete Mark",systemImage:"trash",role:.destructive) {
                let prior=marks;marks.remove(at:i);active=nil;remember(prior)
            }.tint(.red).accessibilityIdentifier("markup.delete")
            Button("Finish",systemImage:"checkmark") {
                active=nil
            }.accessibilityIdentifier("markup.finish")
        }.labelStyle(.iconOnly).frame(height:42).padding(.horizontal,18).glassEffect()
    }
    private func resize(_ i:Int,by factor:Double) {
        let prior=marks
        marks[i]=marks[i].resized(by:factor,in:area)
        remember(prior)
    }
    private var drawing:some View {
        GeometryReader { geometry in
            Canvas { context,size in
                for mark in marks {mark.draw(in:&context,on:base,size:size)}
                pending?.draw(in:&context,on:base,size:size)
                if let i=activeIndex {
                    let frame=marks[i].bounds(size).insetBy(dx:-3,dy:-3)
                    context.stroke(Path(frame),with:.color(.blue),style:StrokeStyle(lineWidth:1,dash:[5,3]))
                    for point in [CGPoint(x:frame.minX,y:frame.minY),CGPoint(x:frame.maxX,y:frame.minY),
                                  CGPoint(x:frame.maxX,y:frame.maxY),CGPoint(x:frame.minX,y:frame.maxY)] {
                        let handle=Path(ellipseIn:CGRect(x:point.x-5,y:point.y-5,width:10,height:10))
                        context.fill(handle,with:.color(.blue))
                        context.stroke(handle,with:.color(.white),lineWidth:1.3)
                    }
                }
            }
            .onChange(of:geometry.size,initial:true){_,size in area=size}
            .contentShape(.rect)
            .gesture(DragGesture(minimumDistance:0).onChanged(drag).onEnded{_ in
                if let pending {marks.append(pending)}
                if let prior=beforeDrag {remember(prior)}
                pending=nil;moving=nil;beforeDrag=nil;draggingHandle=false
            })
            .accessibilityElement().accessibilityLabel("Photo canvas")
            .accessibilityValue("\(marks.count) marks").accessibilityIdentifier("markup.canvas")
        }
    }
    private func drag(_ event:DragGesture.Value) {
        if beforeDrag == nil {
            beforeDrag=marks
            if selecting {
                if let i=activeIndex {
                    let box=marks[i].bounds(area).insetBy(dx:-3,dy:-3)
                    let point=event.startLocation
                    draggingHandle=min(abs(point.x-box.minX),abs(point.x-box.maxX))<16 &&
                                   min(abs(point.y-box.minY),abs(point.y-box.maxY))<16
                }
                if !draggingHandle {active=marks.last(where:{$0.contains(event.startLocation,in:area)})?.id}
                if let i=activeIndex {moving=marks[i]}
            }
        }
        if erasing {
            if let i=marks.lastIndex(where:{$0.contains(event.location,in:area)}) {marks.remove(at:i)}
        } else if selecting {
            guard let original=moving,let i=activeIndex else {return}
            if draggingHandle {
                let bounds=original.bounds(area)
                let initial=hypot(event.startLocation.x-bounds.midX,event.startLocation.y-bounds.midY)
                let current=hypot(event.location.x-bounds.midX,event.location.y-bounds.midY)
                marks[i]=original.resized(by:current/max(initial,1),in:area)
            } else {
                marks[i]=original.moving(by:event.translation,in:area)
            }
        } else {
            if pending == nil {
                pending=Mark(kind:kind,values:ink,text:"",thickness:thickness,points:[.init(event.startLocation,in:area)])
            }
            if kind == .loupe,let first=pending?.points.first {
                pending?.points=[first,.init(event.location,in:area)]
            } else {pending?.points.append(.init(event.location,in:area))}
        }
    }
}
