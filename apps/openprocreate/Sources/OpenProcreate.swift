import SwiftUI
import PhotosUI
import UniformTypeIdentifiers

@main
struct OpenProcreate: App {
    @State private var studio = PaintStudio()
    @Environment(\.scenePhase) private var phase

    var body: some Scene {
        WindowGroup {
            Group {
                if let current = studio.current {
                    CanvasDesk(session:current) { studio.close() }
                        .id(current.id)
                } else { StudioGallery(studio:studio) }
            }
            .preferredColorScheme(.dark)
            .tint(.blue)
            .alert("Gallery",isPresented:Binding(get:{ studio.warning != nil },set:{ if !$0 { studio.warning = nil } })) {
                Button("OK") { studio.warning = nil }
            } message: { Text(studio.warning ?? "") }
            .onChange(of:phase) { _, next in if next != .active { studio.current?.save() } }
        }
    }
}

private struct ShelfEntry: Identifiable {
    var work: Artwork
    var stack: String?
    var count = 1
    var id: UUID { work.id }
}

struct StudioGallery: View {
    let studio: PaintStudio
    @State private var selected = Set<UUID>()
    @State private var selecting = false
    @State private var creating = false
    @State private var custom = false
    @State private var importing = false
    @State private var photo: PhotosPickerItem?
    @State private var renaming: UUID?
    @State private var stacking = false
    @State private var deleting = false
    @State private var draft = ""
    @State private var export: Artwork?

    private var entries: [ShelfEntry] {
        var rows: [ShelfEntry] = []
        var stacks: [String:Int] = [:]
        for item in studio.shelf.works {
            if let stack = studio.stack {
                if item.stack == stack { rows.append(ShelfEntry(work:item)) }
            } else if let name = item.stack {
                if let index = stacks[name] { rows[index].count += 1 }
                else {
                    stacks[name] = rows.count
                    rows.append(ShelfEntry(work:item,stack:name))
                }
            } else { rows.append(ShelfEntry(work:item)) }
        }
        return rows
    }

    var body: some View {
        GeometryReader { geometry in
            let compact = geometry.size.width < 610
            let columns = compact ? 2 : max(3,Int(geometry.size.width/238))
            let gap: CGFloat = compact ? 19 : 36
            let margin: CGFloat = compact ? 19 : 38
            let side = (geometry.size.width-2*margin-CGFloat(columns-1)*gap)/CGFloat(columns)
            VStack(spacing:0) {
                head(compact)
                if selecting { selectionBar }
                Divider()
                if entries.isEmpty {
                    ContentUnavailableView {
                        Label(studio.stack == nil ? "Gallery" : "Empty stack",systemImage:"photo.stack")
                    } description: {
                        Text("Use + to start your next drawing.")
                    } actions: {
                        Button("New canvas") { creating = true }.buttonStyle(.borderedProminent)
                    }
                } else {
                    ScrollView {
                        LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:gap),count:columns),
                                  alignment:.leading,spacing:compact ? 20 : 41) {
                            ForEach(entries) { row in
                                thumb(row,side:side)
                            }
                        }
                        .padding(.horizontal,margin)
                        .padding(.vertical,compact ? 17 : 34)
                    }
                    .scrollIndicators(.hidden)
                }
            }
            .background(Color(white:0.122).ignoresSafeArea())
        }
        .alert("Rename artwork",isPresented:Binding(get:{renaming != nil},set:{ if !$0 { renaming = nil } })) {
            TextField("Artwork name",text:$draft)
            Button("Cancel",role:.cancel) { renaming = nil }
            Button("Rename") { if let id = renaming { studio.rename(id,to:draft) }; renaming = nil }
        }
        .alert("Name stack",isPresented:$stacking) {
            TextField("Stack",text:$draft)
            Button("Cancel",role:.cancel) {}
            Button("Stack") {
                let title = draft.trimmingCharacters(in:.whitespacesAndNewlines)
                studio.group(selected,as:title.isEmpty ? "Stack" : title)
                finishSelection()
            }
        }
        .alert("Delete \(selected.count) artwork\(selected.count == 1 ? "" : "s")?",isPresented:$deleting) {
            Button("Cancel",role:.cancel) { if !selecting { selected = [] } }
            Button("Delete",role:.destructive) { studio.delete(selected); finishSelection() }
        } message: { Text("This permanently removes the selected work from this device.") }
        .sheet(isPresented:$custom) { CustomCanvas { make($0) } }
        .sheet(item:$export) { item in ExportArtwork(art:item) }
        .fileImporter(isPresented:$importing,allowedContentTypes:[.image]) { result in
            guard case .success(let url) = result else { return }
            let access = url.startAccessingSecurityScopedResource()
            defer { if access { url.stopAccessingSecurityScopedResource() } }
            do { studio.importImage(try Data(contentsOf:url),name:url.deletingPathExtension().lastPathComponent) }
            catch { studio.warning = error.localizedDescription }
        }
        .onChange(of:photo) { _, item in
            guard let item else { return }
            Task {
                defer { photo = nil }
                do {
                    if let bytes = try await item.loadTransferable(type:Data.self) { studio.importImage(bytes) }
                } catch { studio.warning = error.localizedDescription }
            }
        }
    }

    private func make(_ item: Artwork) { creating = false; custom = false; studio.create(item) }

    private func finishSelection() { selected.removeAll(); selecting = false }

    private func head(_ compact: Bool) -> some View {
        HStack(spacing:compact ? 14 : 24) {
            if let stack = studio.stack {
                Button { studio.stack = nil; finishSelection() } label: {
                    Image(systemName:"chevron.backward").font(.headline)
                }
                .accessibilityLabel("Gallery")
                Text(stack).font(.headline).lineLimit(1)
            } else {
                Text("OpenProcreate")
                    .font(.system(size:compact ? 22 : 31,weight:.bold,design:.rounded).italic())
                    .tracking(-1).lineLimit(1).minimumScaleFactor(0.65)
            }
            Spacer(minLength:0)
            Button(selecting ? "Done" : "Select") {
                if selecting { finishSelection() } else { selecting = true }
            }
            .accessibilityIdentifier("gallery-select")
            if !selecting {
                Button("Import") { importing = true }
                PhotosPicker(selection:$photo,matching:.images) { Text("Photo") }
                Button { creating = true } label: {
                    Image(systemName:"plus").font(.system(size:22,weight:.semibold))
                        .frame(width:30,height:44).contentShape(Rectangle())
                }
                .accessibilityLabel("New canvas").accessibilityIdentifier("gallery-add")
                .popover(isPresented:$creating,arrowEdge:.top) {
                    CanvasPresets(onMake:make) {
                        creating = false
                        Task { @MainActor in
                            try? await Task.sleep(for:.milliseconds(320))
                            custom = true
                        }
                    }
                    .presentationCompactAdaptation(.popover)
                }
            }
        }
        .font(.system(size:compact ? 15 : 18,weight:.medium))
        .buttonStyle(.plain)
        .foregroundStyle(.white)
        .padding(.horizontal,compact ? 15 : 34)
        .frame(height:compact ? 55 : 67)
        .background(Color(white:0.087))
    }

    private var selectionBar: some View {
        HStack(spacing:22) {
            if studio.stack == nil {
                Button("Stack") { draft = ""; stacking = true }.disabled(selected.count < 2)
            } else {
                Button("Unstack") { studio.group(selected,as:nil); finishSelection() }
            }
            Button("Share") { export = studio.shelf.works.first { selected.contains($0.id) } }
                .disabled(selected.count != 1)
            Button("Duplicate") { studio.duplicate(selected); finishSelection() }
                .accessibilityIdentifier("gallery-duplicate")
            Button("Delete",role:.destructive) { deleting = true }
        }
        .font(.subheadline.weight(.medium))
        .disabled(selected.isEmpty)
        .padding(.vertical,13)
    }

    private func thumb(_ entry: ShelfEntry, side: CGFloat) -> some View {
        let item = entry.work
        return VStack(alignment:.leading,spacing:5) {
            Button {
                if let stack = entry.stack { studio.stack = stack; finishSelection() }
                else if selecting {
                    if !selected.insert(item.id).inserted { selected.remove(item.id) }
                } else { studio.open(item) }
            } label: {
                ZStack(alignment:.bottomTrailing) {
                    if entry.stack != nil {
                        RoundedRectangle(cornerRadius:5).fill(.gray.opacity(0.55))
                            .frame(width:side*0.90,height:side*0.76)
                            .rotationEffect(.degrees(-5)).offset(x:-7,y:-9)
                    }
                    Image(uiImage:PaintRenderer.composite(item,maxEdge:520))
                        .resizable().scaledToFit()
                        .clipShape(RoundedRectangle(cornerRadius:3))
                        .shadow(color:.black.opacity(0.45),radius:5,y:3)
                        .frame(width:side,height:side*0.96,alignment:.bottomLeading)
                    if selecting && entry.stack == nil {
                        Image(systemName:selected.contains(item.id) ? "checkmark.circle.fill" : "circle")
                            .font(.title2).foregroundStyle(.white,.blue)
                            .background(.black.opacity(0.26),in:Circle()).padding(7)
                    }
                }.contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("art-"+(entry.stack ?? item.name))
            .accessibilityLabel(entry.stack ?? item.name)
            .accessibilityValue("\(item.width) × \(item.height) pixels")
            .draggable(item.id.uuidString)
            .dropDestination(for:String.self,isEnabled:entry.stack == nil && !selecting) { values,_ in
                guard let first = values.first,let id = UUID(uuidString:first) else { return }
                withAnimation(.snappy) { studio.reorder(id,onto:item.id) }
            }
            .contextMenu {
                if entry.stack == nil {
                    Button("Rename",systemImage:"pencil") { rename(item) }
                    if let earlier = studio.shelf.neighbor(of:item.id,by:-1) {
                        Button("Move earlier",systemImage:"arrow.backward") { studio.reorder(item.id,onto:earlier) }
                    }
                    if let later = studio.shelf.neighbor(of:item.id,by:1) {
                        Button("Move later",systemImage:"arrow.forward") { studio.reorder(item.id,onto:later) }
                    }
                    Button("Share",systemImage:"square.and.arrow.up") { export = item }
                    Button("Duplicate",systemImage:"square.on.square") { studio.duplicate([item.id]) }
                    Button("Delete",systemImage:"trash",role:.destructive) { selected = [item.id]; deleting = true }
                } else {
                    Button("Open stack",systemImage:"square.stack") { studio.stack = entry.stack }
                }
            }
            Button {
                if let stack = entry.stack { studio.stack = stack }
                else { rename(item) }
            } label: {
                VStack(alignment:.leading,spacing:2) {
                    Text(entry.stack ?? item.name).font(.subheadline.weight(.semibold))
                    Text(entry.stack == nil ? item.dimensions : "\(entry.count) artworks")
                        .font(.caption).foregroundStyle(.secondary)
                }
                .lineLimit(1)
                .frame(maxWidth:.infinity,alignment:.leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("rename-"+item.name)
        }
    }

    private func rename(_ item: Artwork) {
        renaming = item.id
        draft = item.name
    }
}

private struct CanvasPresets: View {
    var onMake: (Artwork) -> Void
    var onCustom: () -> Void
    private let options = [
        ("Square",2048,2048),("Portrait",1200,1600),("Landscape",1920,1080),
        ("A4",2480,3508),("Postcard",1800,1200),("Story",1080,1920)
    ]

    var body: some View {
        VStack(spacing:0) {
            HStack {
                Text("New canvas").font(.title3.bold())
                Spacer()
                Button(action:onCustom) { Image(systemName:"rectangle.badge.plus").font(.title3) }
                    .accessibilityLabel("Custom canvas").accessibilityIdentifier("canvas-custom")
            }
            .padding(17)
            ForEach(options, id:\.0) { option in
                Divider()
                Button {
                    onMake(Artwork("Untitled Artwork",width:option.1,height:option.2))
                } label: {
                    HStack(spacing:11) {
                        RoundedRectangle(cornerRadius:2).stroke(.secondary,lineWidth:1.4)
                            .aspectRatio(CGFloat(option.1)/CGFloat(option.2), contentMode:.fit).frame(width:24,height:24)
                        Text(option.0).font(.body.weight(.medium))
                        Spacer()
                        Text("\(option.1) × \(option.2)px").font(.caption).foregroundStyle(.secondary)
                    }
                    .padding(.horizontal,17).frame(height:54).contentShape(Rectangle())
                }
                .buttonStyle(.plain).accessibilityIdentifier("preset-"+option.0)
            }
        }
        .frame(width:300)
        .preferredColorScheme(.dark)
    }
}

private struct CustomCanvas: View {
    var onMake: (Artwork) -> Void
    @State private var title = ""
    @State private var width = "2048"
    @State private var height = "2048"
    @State private var dpi = "300"
    @State private var clear = false
    @Environment(\.dismiss) private var dismiss

    private var artwork: Artwork? {
        guard let w = Int(width), let h = Int(height), let resolution = Int(dpi),
              (32...4096).contains(w), (32...4096).contains(h), (36...1200).contains(resolution) else { return nil }
        var work = Artwork(title.isEmpty ? "Untitled Artwork" : title,width:w,height:h,dpi:resolution)
        if clear { work.paper = nil }
        return work
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Canvas") {
                    TextField("Untitled Artwork",text:$title).accessibilityIdentifier("canvas-title")
                    LabeledContent("Width") { TextField("px",text:$width).keyboardType(.numberPad).accessibilityIdentifier("canvas-width") }
                    LabeledContent("Height") { TextField("px",text:$height).keyboardType(.numberPad).accessibilityIdentifier("canvas-height") }
                    LabeledContent("DPI") { TextField("DPI",text:$dpi).keyboardType(.numberPad) }
                }
                .multilineTextAlignment(.trailing)
                Section {
                    Toggle("Transparent background",isOn:$clear).accessibilityIdentifier("canvas-transparent")
                    if let artwork {
                        LabeledContent("Maximum layers",value:"\(artwork.layerLimit)")
                    } else { Text("Choose 32–4,096 pixels per side and 36–1,200 DPI.").foregroundStyle(.orange) }
                }
            }
            .navigationTitle("Custom canvas").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement:.cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement:.confirmationAction) {
                    Button("Create") { if let artwork { onMake(artwork) } }.disabled(artwork == nil).accessibilityIdentifier("canvas-create")
                }
            }
        }
    }
}
