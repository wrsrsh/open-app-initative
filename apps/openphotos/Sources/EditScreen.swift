import SwiftUI

private enum Tool: String, CaseIterable, Identifiable {
    case adjust = "Adjust", filters = "Filters", crop = "Crop"
    var id: Self { self }
    var symbol: String {
        switch self { case .adjust: "dial.low"; case .filters: "camera.filters"; case .crop: "crop.rotate" }
    }
}

private enum CropDial: String, CaseIterable, Identifiable {
    case straighten = "Straighten", vertical = "Vertical", horizontal = "Horizontal"
    var id: Self { self }
    var symbol: String {
        switch self {
        case .straighten: "circle.lefthalf.filled"
        case .vertical: "perspective"
        case .horizontal: "perspective"
        }
    }
    var key: WritableKeyPath<Adjustment, Double> {
        switch self {
        case .straighten: \.angle
        case .vertical: \.vertical
        case .horizontal: \.horizontal
        }
    }
}

struct EditScreen: View {
    @Environment(Library.self) private var library
    @Environment(\.dismiss) private var dismiss
    let item: Photo
    @State private var current: Adjustment
    @State private var descriptionText: String
    @State private var tool = Tool.crop
    @State private var dial = Dial.auto
    @State private var crop = CropDial.straighten
    @State private var comparing = false
    @State private var source: UIImage?
    @State private var preview: UIImage?
    @State private var failed = false
    @State private var discard = false
    @State private var revert = false
    @State private var markup = false
    @State private var correctingEyes = false
    @State private var appearance: ColorScheme?
    @State private var history: [Adjustment] = []
    @State private var future: [Adjustment] = []
    @State private var dragStarted: Adjustment?
    @State private var showRatios = false
    @State private var lockedRatio = false
    @State private var pendingCrop: CropBox?
    @State private var settled: CropPreview?
    @State private var leveling: UUID?
    @State private var levelNote: String?
    @State private var manualAngle: Double?
    @State private var autoAngle: Double?

    private struct CropPreview {
        let id = UUID()
        let image: UIImage
        let box: CropBox
    }
    @State private var copying = false
    @State private var ready = false

    init(item: Photo) {
        self.item = item
        _current = State(initialValue: item.edit)
        _descriptionText = State(initialValue: item.accessibilityText)
        _lockedRatio = State(initialValue: item.edit.cropRatio != nil)
    }
    private var changed: Bool { current != item.edit || descriptionText != item.accessibilityText }
    private var background: Color { Color(uiColor: tool == .crop ? .systemGray6 : .systemBackground) }

    private var displayedImage: UIImage? {
        if comparing { return source }
        return settled?.image ?? preview ?? source
    }

    private var panelHeight: CGFloat {
        if tool != .crop { return 190 }
        return showRatios ? 183 : 199
    }

    private func topSpacing(in geometry: GeometryProxy) -> CGFloat {
        let available = geometry.size.height - panelHeight - 47
        let canvasWidth = max(0, geometry.size.width - (tool == .crop ? 20 : 0))
        let image = displayedImage?.size ?? CGSize(width: CGFloat(max(1, item.width)), height: CGFloat(max(1, item.height)))
        let fitted = canvasWidth * image.height / max(image.width, 1)
        let spare = max(0, available - fitted)
        if tool == .crop {
            // Leave a little breathing room for the crop handles on tall images.
            let target = max(0, min(43, (geometry.size.height - 620) * 0.36))
            return min(spare, target)
        }
        let insets = geometry.safeAreaInsets
        let center = panelHeight - 41 + insets.bottom - insets.top
        return min(max(0, center), spare)
    }

    private var editorTitle: some View {
        Group {
            if tool == .crop {
                Button {
                    if autoAngle == current.angle, let previous = manualAngle {
                        mutate { $0.angle = previous }
                        autoAngle = nil
                    } else {
                        leveling = UUID()
                    }
                    crop = .straighten
                    showRatios = false
                } label: {
                    HStack(spacing: 3) {
                        if leveling == nil {
                            Image(systemName: "wand.and.stars").font(.caption2)
                        } else {
                            ProgressView().controlSize(.mini)
                        }
                        Text("AUTO").font(.caption2.weight(.medium))
                    }
                    .lineLimit(1).minimumScaleFactor(0.72)
                    .padding(.horizontal, 5).padding(.vertical, 4)
                    .foregroundStyle(autoAngle == current.angle ? Color.black : Color.secondary)
                    .background(autoAngle == current.angle ? Color.yellow : Color.clear,
                                in: .rect(cornerRadius: 5))
                    .overlay { RoundedRectangle(cornerRadius: 5).stroke(.secondary.opacity(0.45), lineWidth: 1) }
                }
                .accessibilityLabel("Auto Straighten")
                .accessibilityIdentifier("crop.auto")
                .accessibilityAddTraits(autoAngle == current.angle ? .isSelected : [])
                .disabled(!ready || leveling != nil)
            } else {
                Text(tool.rawValue).textCase(.uppercase).font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(1).minimumScaleFactor(0.75)
                    .accessibilityAddTraits(.isHeader)
            }
        }
        .frame(maxWidth: .infinity)
    }

    var body: some View {
        GeometryReader { geo in
            VStack(spacing: 0) {
                toolbar
                canvas
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .padding(.top, topSpacing(in: geo))
                panel
                    .frame(maxWidth: .infinity).frame(height: panelHeight)
                    .padding(.bottom, 3)
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .background(background.ignoresSafeArea())
        }
        .preferredColorScheme(appearance)
        .task {
            let url = library.mediaURL(item)
            source = await PhotoRenderer.load(url, movie: false, edit: Adjustment(), size: 1650)
            ready = source != nil
            failed = source == nil
        }
        .task(id: settled?.id) {
            guard settled != nil else { return }
            do { try await Task.sleep(for: .milliseconds(1400)) } catch { return }
            if !Task.isCancelled { withAnimation(.snappy(duration: 0.24)) { settled = nil } }
        }
        .task(id: leveling) {
            guard let source, let token = leveling else { return }
            let original = current
            let result = await AutoStraighten.angle(in: source, edit: original)
            guard !Task.isCancelled, leveling == token else { return }
            leveling = nil
            guard current == original, tool == .crop else { return }
            guard let angle = result else { levelNote = "No horizon detected"; return }
            guard abs(angle - original.angle) >= 0.1 else { levelNote = "Already level"; return }
            manualAngle = original.angle
            autoAngle = angle
            mutate { $0.angle = angle }
        }
        .task(id: levelNote) {
            guard levelNote != nil else { return }
            do { try await Task.sleep(for: .seconds(2)) } catch { return }
            if !Task.isCancelled { levelNote = nil }
        }
        .task(id: RenderID(edit: current, ready: ready)) {
            guard let source else { return }
            let model = current
            let next = await Task.detached(priority: .userInitiated) {
                PhotoRenderer.rendered(source, edit: model)
            }.value
            guard !Task.isCancelled else { return }
            preview = next
            failed = next == nil
        }
        .confirmationDialog("Revert to the original photo?", isPresented: $revert, titleVisibility: .visible) {
            Button("Revert to Original", role: .destructive) {
                if library.update([item.id], { $0.edit = Adjustment() }) { dismiss() }
            }
        }
        .sheet(isPresented: $copying) { CopyEditsSheet(edit: current) }
        .fullScreenCover(isPresented: $correctingEyes) {
            if let source {
                EyeEditor(source: source, original: current.eyeCorrections ?? []) { spots in
                    mutate { $0.eyeCorrections = spots.isEmpty ? nil : spots }
                }
            }
        }
        .fullScreenCover(isPresented: $markup) {
            if let source {
                MarkupScreen(image: source, adjustment: current, initialDescription: descriptionText) { annotations, description in
                    mutate { $0.annotations = annotations }
                    descriptionText = description
                }
            }
        }
    }

    private struct RenderID: Hashable {
        let edit: Adjustment
        let ready: Bool
    }

    private var toolbar: some View {
        HStack(spacing: 7) {
            CircleControl("Cancel", "xmark") {
                if changed { discard = true } else { dismiss() }
            }
            .accessibilityIdentifier("edit.cancel")
            .confirmationDialog("Are you sure you want to discard your changes?", isPresented: $discard, titleVisibility: .visible) {
                Button("Discard Changes", role: .destructive) { dismiss() }
                Button("Keep Editing", role: .cancel) {}
            }
            HStack(spacing: 0) {
                if tool == .crop {
                    plainTool("Flip", "arrow.left.and.right.righttriangle.left.righttriangle.right") { mutate { $0.mirrorCrop() } }
                    plainTool("Rotate", "rotate.left") { mutate { $0.rotateCrop() } }
                } else {
                    plainTool("Undo", "arrow.uturn.backward") { undo() }.disabled(history.isEmpty)
                    plainTool("Redo", "arrow.uturn.forward") { redo() }.disabled(future.isEmpty)
                }
            }
            .padding(.horizontal, 2).glassEffect(.regular.interactive(), in: .capsule)
            editorTitle
            HStack(spacing: 0) {
                if tool == .crop {
                    Button {
                        withAnimation(.snappy) { showRatios.toggle(); comparing = false; settled = nil }
                    } label: {
                        Image(systemName: "aspectratio").frame(width: 44, height: 44)
                            .foregroundStyle(showRatios ? Color.accentColor : Color.primary)
                    }
                    .accessibilityLabel("Aspect Ratio").accessibilityIdentifier("edit.ratio")
                } else {
                    plainTool("Draw", "pencil.tip.crop.circle") { markup = true }.disabled(!ready)
                }
                Menu {
                    Button("Markup", systemImage: "pencil.tip.crop.circle") { markup = true }.disabled(!ready)
                    Button("Copy Edits", systemImage: "doc.on.doc") { copying = true }
                        .disabled(current.availableEdits.isEmpty)
                    Button("Paste Edits", systemImage: "doc.on.clipboard") {
                        if let copied = library.copiedEdit { mutate { copied.apply(to: &$0) } }
                    }.disabled(library.copiedEdit == nil)
                    Button("Save as Duplicate", systemImage: "plus.square.on.square") { save(asCopy: true) }
                    Menu("Appearance", systemImage: "circle.lefthalf.filled") {
                        Picker("Appearance", selection: $appearance) {
                            Text("System").tag(ColorScheme?.none)
                            Text("Dark").tag(ColorScheme?.some(.dark))
                            Text("Light").tag(ColorScheme?.some(.light))
                        }.pickerStyle(.inline)
                    }
                    Section {
                        Button("Undo", systemImage: "arrow.uturn.backward", action: undo).disabled(history.isEmpty)
                        Button("Redo", systemImage: "arrow.uturn.forward", action: redo).disabled(future.isEmpty)
                        Button("Reset Changes") {
                            mutate { $0 = item.edit }
                            descriptionText = item.accessibilityText
                        }.disabled(!changed)
                        if item.edited { Button("Revert to Original", role: .destructive) { revert = true } }
                    }
                    Section {
                        Button("Red-Eye", systemImage: "eye") { correctingEyes = true }.disabled(!ready)
                    }
                } label: {
                    Image(systemName: "ellipsis").fontWeight(.semibold).frame(width: 44, height: 44)
                }
                .accessibilityLabel("More").accessibilityIdentifier("edit.more")
            }
            .font(.system(size: 20, weight: .medium)).padding(.horizontal, tool == .crop ? 2 : 0)
            .glassEffect(.regular.interactive(), in: .capsule)
            .buttonStyle(.plain)
            Button { save(asCopy: false) } label: {
                Image(systemName: "checkmark").font(.system(size: 22, weight: .medium))
                    .foregroundStyle(changed ? Color.black : Color.secondary)
                    .frame(width: 44, height: 44)
                    .glassEffect(changed ? .regular.tint(.yellow).interactive() : .regular, in: .circle)
            }
            .buttonStyle(.plain).disabled(!changed || failed || !ready)
            .accessibilityLabel("Done").accessibilityIdentifier("edit.done")
        }
        .padding(.horizontal, 11)
    }

    private func plainTool(_ label: String, _ symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).font(.system(size: 20, weight: .medium))
                .frame(width: 44, height: 44).contentShape(Circle())
        }
        .buttonStyle(.plain).accessibilityLabel(label).accessibilityIdentifier("edit.\(label.lowercased())")
    }

    @ViewBuilder private var canvas: some View {
        if let image = displayedImage {
            Image(uiImage: image).resizable().scaledToFit()
                .overlay { if tool == .crop && !comparing { cropHandles } }
                .overlay(alignment: .top) {
                    if comparing {
                        Text("ORIGINAL").font(.caption.bold()).padding(8).background(.thinMaterial, in: .capsule).padding()
                    }
                }
                .padding(.horizontal, tool == .crop ? 10 : 0)
                .contentShape(Rectangle())
                .gesture(cropScale, isEnabled: tool == .crop)
                .onTapGesture { settled = nil; comparing.toggle() }
                .accessibilityLabel("Compare with original")
                .accessibilityValue(comparing ? "Original" : settled == nil ? "Current" : "Adjusting crop")
                .accessibilityIdentifier("edit.preview")
                .accessibilityAction { settled = nil; comparing.toggle() }
        } else if failed {
            ContentUnavailableView("Unable to Load Photo", systemImage: "exclamationmark.circle")
        } else { ProgressView() }
    }

    private var cropScale: some Gesture {
        MagnifyGesture().onChanged { value in
            guard let source else { return }
            begin()
            guard let start = dragStarted else { return }
            let anchor = CGPoint(x: value.startAnchor.x, y: value.startAnchor.y)
            let next = start.cropTransform.magnified(by: value.magnification, around: anchor, source: source.size)
            applyViewport(next)
        }.onEnded { _ in end() }
    }

    private func applyViewport(_ next: CropTransform) {
        current.zoom = next.zoom
        current.x = next.x
        current.y = next.y
        current.cropBox = next.trim
    }

    private var cropZoom: String {
        "\(Int((current.zoom * 100).rounded()))%"
    }

    private var cropHandles: some View {
        GeometryReader { geo in
            let frame = (pendingCrop ?? settled?.box ?? CropBox()).previewRect(geo.size)
            ZStack {
                if pendingCrop != nil || settled != nil {
                    Path { shape in
                        shape.addRect(CGRect(origin: .zero, size: geo.size))
                        shape.addRect(frame)
                    }.fill(.black.opacity(0.58), style: FillStyle(eoFill: true))
                }
                CropLines(active: dragStarted != nil || settled != nil)
                    .frame(width: frame.width, height: frame.height)
                    .position(x: frame.midX, y: frame.midY)
                if lockedRatio && (showRatios || pendingCrop != nil || settled != nil) {
                    Image(systemName: "lock.fill").font(.footnote.bold())
                        .foregroundStyle(.white).padding(8).background(.black.opacity(0.52), in: .circle)
                        .position(x: max(frame.midX, frame.maxX - 22), y: min(frame.midY, frame.minY + 22))
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .contentShape(Rectangle()).gesture(cropDrag(in: geo.size))
        }
    }

    private func cropDrag(in size: CGSize) -> some Gesture {
        DragGesture(minimumDistance: 4).onChanged { drag in
            begin()
            if let frame = CropBox.resized(from: drag.startLocation, by: drag.translation,
                                            in: size, locked: lockedRatio, within: current.cropBox ?? .init()) {
                pendingCrop = frame
                return
            }
            if let start = dragStarted, let source {
                let delta = CGSize(width: drag.translation.width / max(1, size.width),
                                   height: drag.translation.height / max(1, size.height))
                var transform = start.cropTransform
                if transform.ratio == nil && transform.trim == nil && transform.zoom == 1 {
                    // A full, untrimmed image needs room to move without
                    // exposing an empty strip opposite the dragged edge.
                    transform.zoom = min(4, 1 + 2 * max(abs(delta.width), abs(delta.height)))
                }
                applyViewport(transform.panned(by: delta, source: source.size))
            }
        }.onEnded { _ in
            if let pendingCrop, pendingCrop != CropBox() {
                let next = pendingCrop.inside(current.cropBox ?? CropBox())
                if next.width >= 0.025 - 1e-8 && next.height >= 0.025 - 1e-8 {
                    let inward = pendingCrop.width <= 1 && pendingCrop.height <= 1
                    if inward, let image = preview ?? source { settled = CropPreview(image: image, box: pendingCrop) }
                    current.cropBox = next.coversImage ? nil : next
                    if !lockedRatio && current.ratio == .original && !next.coversImage { current.ratio = .freeform }
                    if next.coversImage && current.ratio == .freeform && item.edit.ratio == .original { current.ratio = .original }
                }
            }
            pendingCrop = nil
            end()
        }
    }

    private var panel: some View {
        VStack(spacing: 0) {
            if tool == .crop && !showRatios {
                Text(levelNote ?? readout).textCase(.uppercase).font(.footnote.weight(.medium))
                    .foregroundStyle(.secondary).frame(height: 22)
                    .accessibilityValue(Text(verbatim: cropZoom + " zoom"))
                    .accessibilityIdentifier("crop.readout")
            }
            Spacer(minLength: 0)
            switch tool {
            case .crop:
                if showRatios {
                    CropPanel(edit: current, locked: $lockedRatio, choose: { next in
                        mutate { $0.chooseRatio(next) }
                    }, orient: { portrait in
                        mutate { $0.setPortrait(portrait) }
                    }, reset: {
                        lockedRatio = false
                        mutate { $0.resetCrop() }
                    })
                } else {
                    CropChoices(crop: $crop, edit: current) { mode in
                        mutate { $0[keyPath: mode.key] = 0 }
                    }
                    Ruler(value: Binding(get: { current[keyPath: crop.key] }, set: { current[keyPath: crop.key] = $0 }),
                          range: crop == .straighten ? -45...45 : -100...100,
                          title: crop.rawValue, begin: begin, end: end)
                }
            case .adjust:
                dialRow
                Ruler(value: Binding(get: { current[dial] }, set: { current[dial] = $0 }),
                      range: dial.positive ? 0...100 : -100...100, title: dial.rawValue, begin: begin, end: end)
            case .filters:
                filterRow
                Ruler(value: $current.strength, range: 0...100, title: "Filter intensity", begin: begin, end: end)
                    .opacity(current.look == .original ? 0 : 1)
            }
            toolBar
        }
        .overlay(alignment: .top) {
            if tool != .crop {
                Text(readout).textCase(.uppercase).font(.footnote.weight(.medium))
                    .padding(.horizontal, 10).padding(.vertical, 3)
                    .background(.thinMaterial, in: .capsule)
                    .offset(y: -25)
                    .allowsHitTesting(false)
            }
        }
    }

    private var readout: String {
        switch tool {
        case .crop:
            if showRatios { return current.ratio.label }
            return current.zoom > 1 ? crop.rawValue + " · " + cropZoom : crop.rawValue
        case .adjust: return dial.rawValue
        case .filters: return current.look.rawValue
        }
    }

    private var dialRow: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal) {
                HStack(spacing: 21) {
                    ForEach(Dial.allCases) { value in
                        Button {
                            if value == .auto {
                                mutate { $0[value] = $0[value] == 0 ? 75 : 0 }
                            } else if dial == value && current[value] != 0 {
                                mutate { $0[value] = 0 }
                            }
                            dial = value
                            withAnimation(.snappy) { proxy.scrollTo(value, anchor: .center) }
                        } label: {
                            ZStack {
                                Circle().stroke(Color.secondary.opacity(0.65), lineWidth: 1.8)
                                Circle().trim(from: 0, to: abs(current[value]) / 100)
                                    .stroke(.yellow, lineWidth: 2).rotationEffect(.degrees(-90))
                                if current[value] != 0 {
                                    Text("\(Int(current[value]))").font(.caption.bold()).monospacedDigit()
                                } else { Image(systemName: value.symbol).font(.system(size: 20, weight: .medium)) }
                            }
                            .frame(width: 49, height: 49)
                            .background(dial == value ? Color.secondary.opacity(0.27) : Color.clear, in: .circle)
                        }
                        .buttonStyle(.plain).id(value).accessibilityLabel(value.rawValue)
                            .accessibilityIdentifier("dial.\(value.rawValue)")
                    }
                }.padding(.horizontal, 185).frame(height: 58)
            }
            .scrollIndicators(.hidden)
            .onAppear { proxy.scrollTo(dial, anchor: .center) }
        }.frame(height: 58)
    }

    private var filterRow: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal) {
                HStack(spacing: 2) {
                    ForEach(Look.adjustments) { style in
                        Button {
                            mutate { $0.look = style; $0.strength = 100 }
                            withAnimation(.snappy) { proxy.scrollTo(style, anchor: .center) }
                        } label: {
                            Thumbnail(item: example(style), size: 184)
                                .frame(width: 49, height: 52).clipShape(.rect(cornerRadius: 3))
                                .overlay {
                                    if style == current.look {
                                        RoundedRectangle(cornerRadius: 6).stroke(.white, lineWidth: 3).shadow(radius: 3)
                                    }
                                }
                        }
                        .buttonStyle(.plain).id(style)
                        .accessibilityAddTraits(style == current.look ? .isSelected : [])
                        .accessibilityLabel(style.rawValue).accessibilityIdentifier("filter.\(style.rawValue)")
                    }
                }.padding(.horizontal, 185).frame(height: 62)
            }.scrollIndicators(.hidden)
                .onAppear { proxy.scrollTo(current.look, anchor: .center) }
        }.frame(height: 62)
    }

    private func example(_ look: Look) -> Photo {
        var photo = item
        photo.edit = current
        photo.edit.look = look
        photo.edit.strength = 100
        return photo
    }

    private var toolBar: some View {
        HStack(spacing: 0) {
            ForEach(Tool.allCases) { value in
                Button {
                    withAnimation(.snappy) { tool = value; comparing = false; showRatios = false; settled = nil; leveling = nil }
                } label: {
                    VStack(spacing: 3) {
                        Image(systemName: value.symbol).font(.system(size: 20))
                        Text(value.rawValue).font(.system(size: 10, weight: .medium))
                    }
                    .frame(width: 48, height: 60).contentShape(Rectangle())
                    .overlay(alignment: .top) {
                        if tool == value {
                            Image(systemName: "arrowtriangle.down.fill").font(.system(size: 5))
                                .foregroundStyle(.yellow).offset(y: 3)
                        }
                    }
                    .foregroundStyle(tool == value ? .primary : .secondary)
                }
                .buttonStyle(.plain).accessibilityIdentifier("edit.\(value.rawValue)")
                .accessibilityAddTraits(tool == value ? .isSelected : [])
            }
        }.padding(.horizontal, 12).glassEffect(.regular, in: .capsule)
    }

    private func begin() {
        comparing = false
        settled = nil
        levelNote = nil
        if dragStarted == nil { dragStarted = current }
    }
    private func end() {
        if let original = dragStarted, original != current {
            history.append(original)
            future.removeAll()
        }
        dragStarted = nil
    }
    private func mutate(_ block: (inout Adjustment) -> Void) { begin(); block(&current); end() }
    private func undo() {
        settled = nil
        if let previous = history.popLast() {
            future.append(current)
            current = previous
            lockedRatio = current.cropRatio != nil
        }
    }
    private func redo() {
        settled = nil
        if let next = future.popLast() {
            history.append(current)
            current = next
            lockedRatio = current.cropRatio != nil
        }
    }
    private func save(asCopy: Bool) {
        let success: Bool
        if asCopy {
            var result = item
            result.id = UUID().uuidString
            result.added = .now
            result.edit = current
            result.accessibilityText = descriptionText
            result.viewed = nil
            result.shared = nil
            success = library.change { $0.photos.append(result) }
        } else {
            success = library.update([item.id]) {
                $0.edit = current
                $0.accessibilityText = descriptionText
            }
        }
        if success { dismiss() }
    }
}

private struct CropChoices: View {
    @Binding var crop: CropDial
    let edit: Adjustment
    let reset: (CropDial) -> Void

    var body: some View {
        HStack(spacing: 21) {
            ForEach(CropDial.allCases) { mode in
                let amount = edit[keyPath: mode.key]
                Button {
                    if mode == crop, amount != 0 { reset(mode) }
                    else { withAnimation(.snappy) { crop = mode } }
                } label: {
                    ZStack {
                        Circle().stroke(Color.secondary.opacity(0.65), lineWidth: 1.7)
                        if amount != 0 {
                            let span: Double = mode == .straighten ? 45 : 100
                            Circle().trim(from: 0, to: min(1, abs(amount) / span))
                                .stroke(.yellow, lineWidth: 2).rotationEffect(.degrees(-90))
                            Text(amount, format: .number.precision(.fractionLength(0...1)))
                                .font(.subheadline.weight(.medium)).monospacedDigit()
                                .lineLimit(1).minimumScaleFactor(0.75).padding(4)
                        } else {
                            cropMark(mode).frame(width: 21, height: 21)
                        }
                    }
                    .frame(width: 49, height: 49)
                    .background(crop == mode ? Color.secondary.opacity(0.09) : Color.clear, in: .circle)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(mode.rawValue)
                .accessibilityValue(amount.formatted(.number.precision(.fractionLength(0...1))))
                .accessibilityIdentifier("crop." + mode.rawValue)
                .accessibilityAddTraits(crop == mode ? .isSelected : [])
            }
        }
        .frame(height: 58)
        .offset(x: crop == .vertical ? 0 : crop == .straighten ? 70 : -70)
    }

    private func cropMark(_ mode: CropDial) -> some View {
        Canvas { context, size in
            let bounds = CGRect(origin: .zero, size: size)
            if mode == .straighten {
                var half = Path()
                half.addArc(center: CGPoint(x: bounds.midX, y: bounds.midY), radius: 8.5,
                            startAngle: .degrees(180), endAngle: .degrees(360), clockwise: false)
                half.closeSubpath()
                context.fill(half, with: .color(.primary))
                context.fill(Path(ellipseIn: bounds.insetBy(dx: 2, dy: 2)), with: .color(.secondary.opacity(0.35)))
            } else {
                var frame = Path()
                frame.move(to: CGPoint(x: 6, y: 2))
                frame.addLine(to: CGPoint(x: 15, y: 2))
                frame.addLine(to: CGPoint(x: 20, y: 17))
                frame.addLine(to: CGPoint(x: 1, y: 17))
                frame.closeSubpath()
                context.fill(frame, with: .color(.primary))
            }
            let baseline = mode == .straighten ? bounds.midY : 19
            context.fill(Path(CGRect(x: 0, y: baseline, width: size.width, height: 1.5)), with: .color(.primary))
        }
        .rotationEffect(.degrees(mode == .horizontal ? 90 : 0))
    }
}

private struct CropLines: View {
    let active: Bool
    var body: some View {
        Canvas { context, size in
            let w = size.width, h = size.height
            if active {
                for n in [1.0/3, 2.0/3] {
                    var grid = Path()
                    grid.move(to: .init(x: 0, y: n * h)); grid.addLine(to: .init(x: w, y: n * h))
                    grid.move(to: .init(x: n * w, y: 0)); grid.addLine(to: .init(x: n * w, y: h))
                    context.stroke(grid, with: .color(.white.opacity(0.85)), lineWidth: 1)
                }
            }
            for x in [0.0, w] {
                for y in [0.0, h] {
                    var handle = Path()
                    handle.move(to: .init(x: x, y: y + (y == 0 ? 18 : -18)))
                    handle.addLine(to: .init(x: x, y: y))
                    handle.addLine(to: .init(x: x + (x == 0 ? 18 : -18), y: y))
                    context.stroke(handle, with: .color(.primary), lineWidth: 3)
                }
            }
            var marks = Path()
            for y in [0.0, h] {
                marks.move(to: .init(x: w/2 - 13, y: y)); marks.addLine(to: .init(x: w/2 + 13, y: y))
            }
            for x in [0.0, w] {
                marks.move(to: .init(x: x, y: h/2 - 13)); marks.addLine(to: .init(x: x, y: h/2 + 13))
            }
            context.stroke(marks, with: .color(.primary), lineWidth: 3)
        }.allowsHitTesting(false)
    }
}

private struct Ruler: View {
    @Binding var value: Double
    let range: ClosedRange<Double>
    let title: String
    let begin: () -> Void
    let end: () -> Void
    @State private var initial: Double?
    var body: some View {
        Canvas { context, size in
            let mid = size.width / 2
            for step in stride(from: Int(range.lowerBound), through: Int(range.upperBound), by: 2) {
                let x = mid + (Double(step) - value) * 4.5
                if x >= 12 && x < size.width - 12 {
                    let frame = CGRect(x: x, y: 23, width: 1.5, height: 14)
                    context.fill(Path(frame), with: .color(.secondary.opacity(step % 10 == 0 ? 0.95 : 0.64)))
                }
            }
            context.fill(Path(CGRect(x: mid - 1, y: 9, width: 2, height: 28)), with: .color(.yellow))
        }
        .frame(height: 56).contentShape(Rectangle())
        .gesture(DragGesture(minimumDistance: 0).onChanged { gesture in
            if initial == nil { initial = value; begin() }
            let next = (initial ?? 0) - gesture.translation.width / 4.5
            value = min(range.upperBound, max(range.lowerBound, next.rounded()))
        }.onEnded { _ in initial = nil; end() })
        .accessibilityElement().accessibilityLabel(title)
        .accessibilityValue("\(Int(value))")
        .accessibilityIdentifier("edit.ruler")
        .accessibilityAdjustableAction { direction in
            begin()
            value = min(range.upperBound, max(range.lowerBound, value + (direction == .increment ? 1 : -1)))
            end()
        }
    }
}
