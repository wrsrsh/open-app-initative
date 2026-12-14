import SwiftUI

private enum PaperOverlay: Identifiable {
    case library, words, layers, templates
    var id: Self { self }
}

struct CollageEditor: View {
    let desk: DiscoveryDesk
    let original: ScrapbookPage
    @State private var history: PageHistory
    @State private var overlay: PaperOverlay?
    @State private var drawing = false
    @State private var ink = 0x171717
    @State private var preview = false
    @State private var discard = false
    @State private var words = ""
    @State private var editingText: UUID?
    @State private var name: String
    @State private var exporting = false
    @State private var output: UIImage?
    @State private var problem: String?
    @State private var problemTitle = "Export unavailable"
    @Environment(\.dismiss) private var dismiss

    private let palette = [0x171717,0xFFFFFF,0xE60023,0xF4B444,0xFF6693,0x8D51DB,0x1FA98C,0x247AEF]
    private var page:ScrapbookPage { history.page }
    private var empty: Bool { page.pieces.isEmpty }
    private var changed: Bool {
        let initial = original.title == "Untitled collage" ? "" : original.title
        return original != page || name != initial
    }

    init(desk:DiscoveryDesk,original:ScrapbookPage) {
        self.desk = desk
        self.original = original
        _history = State(initialValue:PageHistory(original))
        _name = State(initialValue:original.title == "Untitled collage" ? "" : original.title)
    }

    var body: some View {
        VStack(spacing:0) {
            if preview { review }
            else {
                header
                stage
                if drawing { colorPicker }
                else if let item = history.focused { tools(item) }
                dock
            }
        }
        .background(Color.white.ignoresSafeArea())
        .foregroundStyle(Color.pinText)
        .buttonStyle(.plain)
        .sheet(item:$overlay) { panel in
            switch panel {
            case .library: library
            case .words: caption
            case .layers: layers
            case .templates:
                StarterGallery(desk:desk) { style in
                    history.start(style)
                    drawing = false
                    overlay = nil
                }
            }
        }
        .confirmationDialog("Discard your changes?",isPresented:$discard,titleVisibility:.visible) {
            Button("Discard changes",role:.destructive) { dismiss() }
            Button("Keep editing",role:.cancel) {}
        } message: { Text("Any version you already saved will stay in your library.") }
        .sheet(isPresented:Binding(get:{output != nil},set:{if !$0 {output = nil}})) {
            if let output { ActivityExport(image:output) }
        }
        .alert(problemTitle,isPresented:Binding(get:{problem != nil},set:{ if !$0 { problem = nil } })) {
            Button("OK") { problem = nil }
        } message: { Text(problem ?? "") }
    }

    private var header: some View {
        HStack(spacing:5) {
            icon("xmark","Close","collage-close") {
                if changed { discard = true } else { dismiss() }
            }
            icon("arrow.uturn.backward","Undo","collage-undo") { history.undo() }.disabled(!history.canUndo)
            icon("arrow.uturn.forward","Redo","collage-redo") { history.redo() }.disabled(!history.canRedo)
            Spacer()
            icon("square.3.layers.3d","Layers","collage-layers") { overlay = .layers }.disabled(empty)
            Button("Next") { preview = true; drawing = false }
                .buttonStyle(PinCapsuleStyle(ink:empty ? .gray : .white,color:empty ? .pinGray : .pinRed,height:43))
                .disabled(empty).accessibilityIdentifier("collage-next")
        }.padding(.horizontal,9).padding(.bottom,8)
    }

    private var stage: some View {
        ZStack {
            DottedPaper()
            GeometryReader { geo in
                let width = min(geo.size.width-12,max(100,geo.size.height-12)*0.76)
                ZStack {
                    PageCanvas(desk:desk,page:page,selected:drawing ? nil : history.selected,
                               select:{ history.selected = $0 },replace:{ piece in
                        history.change { $0.replace(piece) }
                    })
                    .opacity(empty && !drawing ? 0 : 1)
                    .allowsHitTesting(!drawing)
                    .shadow(color:.black.opacity(0.08),radius:6)
                    if drawing {
                        DrawingInput(color:ink) { points in
                            history.append(.line(points),color:ink)
                            history.selected = nil
                        }
                    }
                    if empty && !drawing { intro }
                }
                .frame(width:width,height:width/0.76)
                .position(x:geo.size.width/2,y:geo.size.height/2)
            }
        }
        .clipShape(.rect(cornerRadius:23))
        .padding(.horizontal,13)
        .accessibilityElement(children:.contain)
        .accessibilityIdentifier("collage-paper")
    }

    private var intro: some View {
        CollageStarter(desk:desk, browse:{ overlay = .library }, templates:{ overlay = .templates })
    }

    private func icon(_ symbol:String,_ label:String,_ id:String,_ action:@escaping ()->Void) -> some View {
        Button(action:action) {
            Image(systemName:symbol).font(.system(size:20,weight:.medium))
                .frame(width:42,height:42).contentShape(Rectangle())
        }.accessibilityLabel(label).accessibilityIdentifier(id)
    }

    private var dock: some View {
        HStack(spacing:13) {
            icon(drawing ? "checkmark" : "scribble","Draw","collage-draw") {
                drawing.toggle()
                history.selected = nil
            }
            icon("textformat","Text","collage-text") {
                editingText = nil
                words = ""
                drawing = false
                overlay = .words
            }
            Button {
                overlay = .library
                drawing = false
            } label: {
                Image(systemName:"plus").font(.title2.bold())
                    .frame(width:52,height:52).background(Color.pinGray,in:Circle())
            }.accessibilityLabel("Add an image").accessibilityIdentifier("collage-add")
            icon("photo.on.rectangle","Photos","collage-photos") { drawing = false; overlay = .library }
            Menu {
                if empty {
                    Button { drawing = false; overlay = .templates } label: {
                        Label("Templates",systemImage:"rectangle.stack")
                    }
                    .accessibilityIdentifier("collage-template-menu")
                    Divider()
                }
                ForEach(palette,id:\.self) { color in
                    Button {
                        history.change { $0.background = color }
                    } label: { Label(String(format:"#%06X",color),systemImage:"circle.fill").tint(Color(pin:color)) }
                }
            } label: {
                Image(systemName:"paintpalette").font(.system(size:22)).frame(width:43,height:43)
            }.accessibilityLabel("Paper color").accessibilityIdentifier("paper-menu")
        }.padding(.top,15).padding(.bottom,7)
    }

    private var colorPicker: some View {
        HStack(spacing:11) {
            ForEach(palette,id:\.self) { color in
                Button { ink = color } label: {
                    Circle().fill(Color(pin:color)).frame(width:28,height:28)
                        .overlay(Circle().stroke(.black.opacity(0.14)))
                        .overlay { if ink == color { Circle().stroke(.black,lineWidth:2).padding(-3) } }
                }.accessibilityLabel(String(format:"Color #%06X",color))
            }
        }.padding(.top,12)
    }

    private func tools(_ item:Cutout) -> some View {
        ScrollView(.horizontal) {
            HStack(spacing:6) {
                if case .words(let text) = item.content {
                    icon("pencil","Edit text","piece-edit-text") {
                        editingText = item.id
                        words = text
                        ink = item.color
                        overlay = .words
                    }
                }
                if let _ = item.image {
                    Menu {
                        ForEach(ImageShape.allCases,id:\.self) { option in
                            Button(option.rawValue) {
                                var next = item
                                next.shape = option
                                history.change { $0.replace(next) }
                            }
                        }
                    } label: {
                        Label(item.shape.rawValue,systemImage:"crop").padding(.horizontal,12)
                            .frame(height:39).background(Color.pinGray,in:Capsule())
                    }.accessibilityIdentifier("piece-shape")
                }
                icon("square.2.layers.3d.top.filled","Bring forward","piece-up") {
                    history.change { $0.move(item.id,by:1) }
                }
                icon("square.2.layers.3d.bottom.filled","Send backward","piece-down") {
                    history.change { $0.move(item.id,by:-1) }
                }
                icon("rotate.right","Rotate","piece-rotate") { transform(item,angle:15) }
                icon("plus.magnifyingglass","Larger","piece-larger") { transform(item,scale:1.16) }
                icon("minus.magnifyingglass","Smaller","piece-smaller") { transform(item,scale:0.87) }
                icon("plus.square.on.square","Duplicate","piece-copy") {
                    var copy:UUID?
                    history.change { copy = $0.copy(item.id) }
                    history.selected = copy
                }
                icon("trash","Remove","piece-remove") {
                    history.change { $0.pieces.removeAll { $0.id == item.id } }
                }.foregroundStyle(Color.pinRed)
            }.padding(.horizontal,14).padding(.top,9)
        }.scrollIndicators(.hidden)
    }

    private func transform(_ item:Cutout,scale:Double = 1,angle:Double = 0) {
        var next = item
        next.adjust(x:item.x,y:item.y,width:item.width*scale,angle:item.angle+angle)
        history.change { $0.replace(next) }
    }

    private var library: some View {
        NavigationStack {
            ScrollView {
                IdeaGrid(desk:desk,items:desk.allIdeas,prefix:"scrap") { photo in
                    history.append(.photo(photo.id))
                    overlay = nil
                }.padding(.horizontal,10)
            }
            .navigationTitle("Choose a pin").navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Cancel") { overlay = nil } }
        }
    }

    private var caption: some View {
        NavigationStack {
            VStack(spacing:20) {
                TextField("Type your text",text:$words,axis:.vertical)
                    .multilineTextAlignment(.center)
                    .font(.system(size:34,weight:.bold))
                    .lineLimit(1...4)
                    .accessibilityIdentifier("collage-words")
                colorPicker
                Button(editingText == nil ? "Add text" : "Apply text") {
                    let text = String(words.trimmingCharacters(in:.whitespacesAndNewlines).prefix(180))
                    if let editingText,var layer = page.piece(editingText) {
                        layer.content = .words(text)
                        layer.color = ink
                        history.change { $0.replace(layer) }
                    } else {
                        history.append(.words(text),color:ink)
                    }
                    overlay = nil
                }
                .buttonStyle(.actionPin)
                .disabled(words.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty)
                .accessibilityIdentifier("collage-insert-text")
                Spacer()
            }
            .padding(22)
            .navigationTitle("Text").navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Cancel") { overlay = nil } }
        }.presentationDetents([.medium,.large])
    }

    private var layers: some View {
        NavigationStack {
            List(Array(page.pieces.reversed())) { item in
                Button {
                    history.selected = item.id
                    drawing = false
                    overlay = nil
                } label: {
                    HStack(spacing:12) {
                        switch item.content {
                        case .photo(let id):
                            if let pin = desk.pin(id) {
                                PinPicture(desk:desk,pin:pin).frame(width:50,height:50).clipShape(.rect(cornerRadius:9))
                                Text(pin.title)
                            }
                        case .words(let text): Label(text,systemImage:"textformat")
                        case .line: Label("Drawing",systemImage:"scribble")
                        }
                        Spacer()
                        if item.id == history.selected { Image(systemName:"checkmark").accessibilityHidden(true) }
                    }
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(item.id == history.selected ? .isSelected : [])
            }
            .navigationTitle("Layers").navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Done") { overlay = nil } }
        }.presentationDetents([.medium,.large])
    }

    private var review: some View {
        VStack(spacing:9) {
            HStack {
                icon("chevron.backward","Keep editing","back-to-editor") { preview = false }
                Spacer()
                Text("Preview").font(.headline)
                Spacer()
                if exporting { ProgressView().frame(width:42,height:42) }
                else { icon("square.and.arrow.up","Export image","export-collage") { export() } }
            }
            ScrollView {
                PageCanvas(desk:desk,page:page)
                    .aspectRatio(0.76,contentMode:.fit)
                    .frame(maxWidth:280)
                    .shadow(color:.black.opacity(0.14),radius:11)
                    .padding(.vertical,18)
                TextField("Add a title",text:$name)
                    .font(.title2.weight(.semibold)).padding(.horizontal,14)
                    .frame(height:56).background(Color.pinGray,in:RoundedRectangle(cornerRadius:13))
                    .accessibilityIdentifier("collage-title")
                Text("Your collage will stay private on this device.")
                    .font(.footnote).foregroundStyle(.secondary).padding(.vertical,8)
            }.scrollDismissesKeyboard(.interactively)
            Button("Save draft") {
                var saved = page
                saved.title = name
                do {
                    try desk.storePage(saved)
                } catch {
                    problemTitle = "Collage not saved"
                    switch error as? DiscoveryArchive.PageSaveError {
                    case .readOnly:
                        problem = "This library is read-only. You can still export the image."
                    case .invalidContent:
                        problem = "A piece can’t be saved. Check the layers or export the image."
                    case .busy, nil:
                        problem = "Your edits are still here. Try saving again or export the image."
                    }
                }
            }.buttonStyle(.actionPin).accessibilityIdentifier("save-collage")
        }.padding(.horizontal,17).padding(.bottom,9)
    }

    private func export() {
        let document = page
        problemTitle = "Export unavailable"
        exporting = true
        Task {
            defer { exporting = false }
            var files: [String:UIImage] = [:]
            for id in Set(document.images) {
                guard let idea = desk.pin(id), let image = await IdeaImages.image(idea,desk:desk,full:true) else {
                    problem = "One image could not be opened. Edit the page before exporting."
                    return
                }
                files[id] = image
            }
            let canvas = PageCanvas(desk:desk,page:document,rendered:files).frame(width:760,height:1000)
            let renderer = ImageRenderer(content:canvas)
            renderer.scale = 2
            guard let image = renderer.uiImage else { problem = "Unable to render the collage."; return }
            output = image
        }
    }
}

private struct DottedPaper: View {
    var body: some View {
        Canvas { context,size in
            context.fill(Path(CGRect(origin:.zero,size:size)),with:.color(Color(pin:0xFAF9FA)))
            for y in stride(from:10.0,to:size.height,by:19) {
                for x in stride(from:10.0,to:size.width,by:19) {
                    let point = CGRect(x:x,y:y,width:2.2,height:2.2)
                    context.fill(Path(ellipseIn:point),with:.color(.black.opacity(0.105)))
                }
            }
        }
    }
}
