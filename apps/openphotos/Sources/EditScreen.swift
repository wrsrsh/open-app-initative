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

    var body: some View {
        GeometryReader { geo in
            VStack(spacing: 0) {
                toolbar
                canvas
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .padding(.top, tool == .crop ? max(0, min(54, (geo.size.height - 650) * 0.45)) : 0)
                panel
                    .frame(maxWidth: .infinity).frame(height: 226)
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
        HStack(spacing: 12) {
            CircleControl("Cancel", "xmark") {
                if changed { discard = true } else { dismiss() }
            }
            .accessibilityIdentifier("edit.cancel")
            .confirmationDialog("Are you sure you want to discard your changes?", isPresented: $discard, titleVisibility: .visible) {
                Button("Discard Changes", role: .destructive) { dismiss() }
                Button("Keep Editing", role: .cancel) {}
            }
            HStack(spacing: 8) {
                if tool == .crop {
                    plainTool("Flip", "arrow.left.and.right.righttriangle.left.righttriangle.right") { mutate { $0.mirrorCrop() } }
                    plainTool("Rotate", "rotate.left") { mutate { $0.rotateCrop() } }
                } else {
                    plainTool("Undo", "arrow.uturn.backward") { undo() }.disabled(history.isEmpty)
                    plainTool("Redo", "arrow.uturn.forward") { redo() }.disabled(future.isEmpty)
                }
            }
            .padding(.horizontal, 2).glassEffect(.regular.interactive(), in: .capsule)
            Spacer(minLength: 0)
            HStack(spacing: 8) {
                if tool == .crop {
                    Button {
                        withAnimation(.snappy) { showRatios.toggle(); comparing = false }
                    } label: {
                        Image(systemName: "aspectratio").frame(width: 44, height: 44)
                            .foregroundStyle(showRatios ? Color.yellow : Color.primary)
                    }
                    .accessibilityLabel("Aspect Ratio").accessibilityIdentifier("edit.ratio")
                }
                Menu {
                    Button("Markup", systemImage: "pencil.tip.crop.circle") { markup = true }.disabled(!ready)
                    Button("Copy Edits", systemImage: "doc.on.doc") { copying = true }
                        .disabled(current.availableEdits.isEmpty)
                    Button("Paste Edits", systemImage: "doc.on.clipboard") {
                        if let copied = library.copiedEdit { mutate { copied.apply(to: &$0) } }
                    }.disabled(library.copiedEdit == nil)
                    Button("Save as Duplicate", systemImage: "plus.square.on.square") { save(asCopy: true) }
                    Button("Red-Eye", systemImage: "eye") { correctingEyes = true }.disabled(!ready)
                    Menu("Appearance", systemImage: "circle.lefthalf.filled") {
                        Button("System") { appearance = nil }
                        Button("Light") { appearance = .light }
                        Button("Dark") { appearance = .dark }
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
        .padding(.horizontal, 16)
    }

    private func plainTool(_ label: String, _ symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).font(.system(size: 20, weight: .medium))
                .frame(width: 44, height: 44).contentShape(Circle())
        }
        .buttonStyle(.plain).accessibilityLabel(label).accessibilityIdentifier("edit.\(label.lowercased())")
    }

    @ViewBuilder private var canvas: some View {
        if let image = comparing ? source : preview ?? source {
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
                .onTapGesture { comparing.toggle() }
                .accessibilityLabel("Compare with original")
                .accessibilityIdentifier("edit.preview")
                .accessibilityAction { comparing.toggle() }
        } else if failed {
            ContentUnavailableView("Unable to Load Photo", systemImage: "exclamationmark.circle")
        } else { ProgressView() }
    }

    private var cropScale: some Gesture {
        MagnifyGesture().onChanged { value in
            begin()
            current.zoom = min(5, max(1, (dragStarted?.zoom ?? 1) * value.magnification))
            if current.zoom == 1 { current.x = 0; current.y = 0 }
        }.onEnded { _ in end() }
    }
    private var cropHandles: some View {
        GeometryReader { geo in
            let frame = (pendingCrop ?? CropBox()).previewRect(geo.size)
            ZStack {
                if pendingCrop != nil {
                    Path { shape in
                        shape.addRect(CGRect(origin: .zero, size: geo.size))
                        shape.addRect(frame)
                    }.fill(.black.opacity(0.58), style: FillStyle(eoFill: true))
                }
                CropLines(active: dragStarted != nil)
                    .frame(width: frame.width, height: frame.height)
                    .position(x: frame.midX, y: frame.midY)
                if lockedRatio && (showRatios || pendingCrop != nil) {
                    Image(systemName: "lock.fill").font(.footnote.bold())
                        .foregroundStyle(.white).padding(8).background(.black.opacity(0.52), in: .circle)
                        .position(x: frame.midX, y: frame.midY)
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
                                            in: size, locked: lockedRatio) {
                pendingCrop = frame
                return
            }
            if let start = dragStarted {
                if let box = start.cropBox {
                    current.cropBox = box.moved(CGSize(width: drag.translation.width / max(1, size.width),
                                                      height: drag.translation.height / max(1, size.height)))
                    return
                }
                let dx = drag.translation.width / 130
                let dy = drag.translation.height / 130
                current.x = min(1, max(-1, start.x - dx))
                current.y = min(1, max(-1, start.y - dy))
                if start.cropRatio == nil && start.zoom == 1 {
                    current.zoom = min(4, 1 + max(abs(dx), abs(dy)) / 1.8)
                }
            }
        }.onEnded { _ in
            if let pendingCrop, pendingCrop != CropBox() {
                let next = pendingCrop.inside(current.cropBox ?? CropBox())
                if next.width >= 0.025 && next.height >= 0.025 { current.cropBox = next }
            }
            pendingCrop = nil
            end()
        }
    }

    private var panel: some View {
        VStack(spacing: 0) {
            Text(readout).textCase(.uppercase).font(.subheadline.weight(.medium))
                .foregroundStyle(.secondary).frame(height: 22)
            Spacer(minLength: 10)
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
                    CropChoices(crop: $crop)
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
    }

    private var readout: String {
        switch tool {
        case .crop: return showRatios ? current.ratio.label : crop.rawValue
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
                    withAnimation(.snappy) { tool = value; comparing = false; showRatios = false }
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
        if let previous = history.popLast() { future.append(current); current = previous }
    }
    private func redo() {
        if let next = future.popLast() { history.append(current); current = next }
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
    var body: some View {
        HStack(spacing: 21) {
            ForEach(CropDial.allCases) { mode in
                Button { withAnimation(.snappy) { crop = mode } } label: {
                    Image(systemName: mode.symbol).font(.system(size: 20, weight: .medium))
                        .rotationEffect(.degrees(mode == .horizontal ? 90 : 0))
                        .frame(width: 49, height: 49).background(Color.secondary.opacity(0.06), in: .circle)
                        .overlay { Circle().stroke(Color.secondary.opacity(0.65), lineWidth: 1.8) }
                }
                .buttonStyle(.plain).accessibilityLabel(mode.rawValue)
            }
        }
        .frame(height: 58)
        .offset(x: crop == .vertical ? 0 : crop == .straighten ? 70 : -70)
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
