import SwiftUI
import AVKit
import VisionKit

struct ViewerScreen: View {
    @Environment(Library.self) private var library
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var phase
    let request: ViewerRequest
    @State private var focused: String
    @State private var actions = PhotoActions()
    @State private var immersive = false
    @State private var info = false
    @State private var editing = false
    @State private var zooming = false
    @State private var seeking = false
    @State private var movie = MoviePlayer()
    @State private var showFrameSaved = false
    @State private var subject: Photo?
    @Namespace private var namespace
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private var movement: Animation? { reduceMotion ? nil : .snappy(duration: 0.3) }

    init(request: ViewerRequest) {
        self.request = request
        _focused = State(initialValue: request.id)
    }
    private var items: [Photo] {
        let available = Dictionary(uniqueKeysWithValues: library.state.photos.map { ($0.id, $0) })
        let selected = request.list.compactMap { available[$0] }
        switch request.scope {
        case .trash: return selected.filter { $0.deletedAt != nil }
        case .hidden: return selected.filter { $0.hidden && $0.deletedAt == nil }
        default:
            if let id = request.albumID, let album = library.state.albums.first(where: { $0.id == id }) {
                return selected.filter { $0.visible && album.items.contains($0.id) }
            }
            return selected.filter(\.visible)
        }
    }

    var body: some View {
        let rows = items
        GeometryReader { geometry in
            ZStack {
                (immersive ? Color.black : Color(uiColor: .systemBackground)).ignoresSafeArea()
                if let item = rows.first(where: { $0.id == focused }) {
                    if info {
                        InfoPanel(item: item, actions: actions) {
                            withAnimation(movement) { info = false }
                        }.id(item.id).transition(.move(edge: .bottom))
                    } else {
                        pages(rows)
                    }
                    if !immersive {
                        if !info {
                            header(item)
                                .padding(.top, geometry.safeAreaInsets.top)
                                .frame(maxHeight: .infinity, alignment: .top)
                                .transition(.opacity)
                        }
                        VStack(spacing: 19) {
                            if !info {
                                if item.isVideo { MovieControls(movie: movie) }
                                Filmstrip(items: rows, focused: $focused)
                            }
                            controls(item)
                        }
                        .padding(.bottom, geometry.safeAreaInsets.bottom + 7)
                        .frame(maxHeight: .infinity, alignment: .bottom)
                        .transition(.opacity)
                    }
                    if showFrameSaved {
                        Label(item.hidden ? "Frame Saved to Hidden" : "Frame Saved", systemImage: "checkmark")
                            .font(.subheadline.bold()).accessibilityIdentifier("movie.frame-saved")
                            .padding(12).glassEffect()
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .ignoresSafeArea()
        }
        .statusBarHidden(immersive || info)
        .photoActions(actions, in: namespace)
        .onAppear {
            actions.scope = request.scope
            actions.albumID = request.albumID
            visit()
        }
        .onDisappear { movie.stop() }
        .onChange(of: focused) { _, _ in visit() }
        .onChange(of: rows.map(\.id)) { old, new in
            guard !new.contains(focused) else { return }
            if new.isEmpty { dismiss() }
            else { focused = new[min(old.firstIndex(of: focused) ?? 0, new.count - 1)] }
        }
        .onChange(of: info) { _, showing in if showing { movie.pause() } }
        .onChange(of: actions.route) { _, route in if route != nil { movie.pause() } }
        .onChange(of: editing) { _, active in
            if active { movie.pause() } else { visit() }
        }
        .onChange(of: phase) { _, next in
            if next != .active { movie.pause() }
        }
        .sheet(item:$subject) { photo in SubjectSheet(photo:photo) }
        .fullScreenCover(isPresented: $editing) {
            if let item = library.photo(focused) {
                if item.isVideo { MovieEditor(item: item) } else { EditScreen(item: item) }
            }
        }
    }

    private func pages(_ rows: [Photo]) -> some View {
        TabView(selection: $focused) {
            ForEach(rows) { item in
                ZStack {
                    if item.isVideo && item.id == focused {
                        PlayerSurface(player: movie.player)
                            .contentShape(Rectangle()).onTapGesture { toggleChrome() }
                    } else if item.isVideo {
                        Thumbnail(item: item, size: 1280, mode: .fit)
                    } else {
                        ZoomableStill(item: item, active: focused == item.id, zooming: $zooming, singleTap: toggleChrome)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .tag(item.id)
                .ignoresSafeArea()
            }
        }
        .tabViewStyle(.page(indexDisplayMode: .never))
        .ignoresSafeArea()
        .simultaneousGesture(
            DragGesture(minimumDistance: 22).onEnded { event in
                guard !zooming, abs(event.translation.height) > abs(event.translation.width) * 1.5 else { return }
                if event.translation.height > 68 { dismiss() }
                if event.translation.height < -64 {
                    withAnimation(movement) { immersive = false; info = true }
                }
            }
        )
    }

    private func header(_ item: Photo) -> some View {
        HStack(spacing: 8) {
            CircleControl("Back", "chevron.left") { dismiss() }.accessibilityIdentifier("viewer.back")
            Spacer()
            Button {
                withAnimation(movement) { info = true }
            } label: {
                VStack(spacing: 0) {
                    Text(item.location.isEmpty ? item.dateLabel : item.location).font(.subheadline.weight(.semibold))
                    Text((item.location.isEmpty ? "" : item.dateLabel + "  ") + item.clockTime)
                        .font(.system(size: 11, weight: .medium))
                }
                .lineLimit(1).minimumScaleFactor(0.75).padding(.horizontal, 20)
                .frame(minWidth: 160, minHeight: 44)
                .glassEffect(.regular.interactive(), in: .capsule)
            }
            .buttonStyle(.plain).accessibilityLabel("Photo Details")
            Spacer()
            Menu {
                MoreMenu(actions: actions, items: [item])
                if item.visible && !item.isVideo {
                    Button("Lift Subject",systemImage:"person.crop.rectangle") {subject=item}
                        .accessibilityIdentifier("viewer.lift")
                }
                if item.isVideo && item.deletedAt == nil {
                    Button(item.hidden ? "Save Frame to Hidden" : "Save Frame", systemImage: "photo") { saveFrame(item) }
                        .accessibilityIdentifier("movie.frame")
                    Menu("Playback Speed", systemImage: "speedometer") {
                        ForEach([0.5, 1, 1.5, 2] as [Float], id: \.self) { speed in
                            Button("\(String(format: "%g", speed))×") { movie.rate = speed; movie.play() }
                        }
                    }
                }
            } label: {
                Image(systemName: "ellipsis").font(.system(size: 19, weight: .semibold))
                    .frame(width: 44, height: 44).glassEffect(.regular.interactive(), in: .circle)
            }
            .buttonStyle(.plain).accessibilityLabel("More").accessibilityIdentifier("viewer.more")
        }
        .padding(.horizontal, 16)
    }

    private func controls(_ item: Photo) -> some View {
        HStack {
            if request.scope == .trash {
                TrashButton(items: [item], permanent: true, label: "Delete") {}
                Spacer()
                Button("Recover") { library.recover([item.id]) }.buttonStyle(.glass).controlSize(.large)
            } else {
                CircleControl("Share", "square.and.arrow.up", size: 48) { actions.share([item], library: library) }
                    .accessibilityIdentifier("viewer.share")
                Spacer(minLength: 4)
                HStack(spacing: 0) {
                    tool(item.favorite ? "Unfavorite" : "Favorite", symbol: item.favorite ? "heart.fill" : "heart", id: "favorite") {
                        library.update([item.id]) { $0.favorite.toggle() }
                    }
                    tool("Info", symbol: info ? "info.circle.fill" : "info.circle", id: "info") {
                        withAnimation(movement) { info.toggle() }
                    }
                    tool("Edit", symbol: "slider.horizontal.3", id: "edit") {
                        editing = true
                    }
                }.glassEffect(.regular.interactive(), in: .capsule)
                Spacer(minLength: 4)
                TrashButton(items: [item]) {}
            }
        }.padding(.horizontal, 28)
    }
    private func tool(_ name: String, symbol: String, id: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 20, weight: .medium))
                .frame(width: 54, height: 48).contentShape(Rectangle())
        }
        .buttonStyle(.plain).accessibilityLabel(name).accessibilityIdentifier("viewer.\(id)")
    }

    private func toggleChrome() {
        withAnimation(movement) { immersive.toggle() }
    }
    private func visit() {
        showFrameSaved = false
        zooming = false
        movie.stop()
        guard let item = library.photo(focused) else { return }
        if item.visible { library.update([item.id]) { $0.viewed = .now } }
        if item.isVideo { movie.open(library.mediaURL(item), duration: item.displayDuration) }
    }
    private func saveFrame(_ item: Photo) {
        movie.pause()
        let url = library.mediaURL(item)
        let second = min(movie.position, max(0, movie.duration - 0.05))
        Task {
            do {
                let frame = try await PhotoRenderer.still(url, second: second)
                guard library.storeFrame(frame, from: item), focused == item.id else { return }
                showFrameSaved = true
                try? await Task.sleep(for: .seconds(2))
                showFrameSaved = false
            } catch { actions.alert = "Unable to save this frame. Try a different point in the video." }
        }
    }
}

struct Filmstrip: View {
    let items: [Photo]
    @Binding var focused: String
    var memory = false
    @State private var start: Int?
    @GestureState private var scrubbing = false

    private func scrub(_ translation: CGFloat) {
        if start == nil { start = items.firstIndex { $0.id == focused } }
        guard let start, !items.isEmpty else { return }
        let offset = Int((translation / (memory ? 33 : 23)).rounded())
        let target = min(max(0, start + offset), items.count - 1)
        if focused != items[target].id { focused = items[target].id }
    }

    var body: some View {
        GeometryReader { geometry in
            ScrollViewReader { reader in
                ScrollView(.horizontal) {
                    LazyHStack(spacing: 3) {
                        ForEach(items) { item in
                            let current = item.id == focused
                            Button {
                                withAnimation(.snappy(duration: 0.18)) { focused = item.id }
                            } label: {
                                Thumbnail(item: item, size: 130)
                                    .frame(width: memory ? (current ? 44 : 30) : (current ? 30 : 20),
                                           height: memory ? 44 : 30)
                                    .clipShape(.rect(cornerRadius: memory ? 5 : 2))
                                    .padding(.horizontal, current ? (memory ? 5 : 10) : 0)
                            }
                            .buttonStyle(.plain).id(item.id)
                            .accessibilityAddTraits(current ? .isSelected : [])
                            .accessibilityLabel(item.title)
                            .accessibilityIdentifier((memory ? "slide." : "strip.") + item.id)
                        }
                    }
                    .padding(.horizontal, max(0, geometry.size.width / 2 - (memory ? 15 : 10)))
                }
                .scrollDisabled(true)
                .scrollIndicators(.hidden)
                .onAppear { reader.scrollTo(focused, anchor: .center) }
                .onChange(of: focused) { _, id in reader.scrollTo(id, anchor: .center) }
                .contentShape(Rectangle())
                // A one-frame scrub can finish inside the selected thumbnail's
                // hit area. Cancel the tap once movement becomes a drag.
                .highPriorityGesture(
                    DragGesture(minimumDistance: 8, coordinateSpace: .global)
                        .updating($scrubbing) { _, active, _ in active = true }
                        .onChanged { scrub($0.translation.width) }
                        .onEnded {
                            scrub($0.translation.width)
                            start = nil
                        }
                )
                .onChange(of: scrubbing) { _, active in if !active { start = nil } }
            }
        }
        .frame(height: memory ? 44 : 30)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(memory ? "slideshow.filmstrip" : "viewer.filmstrip")
    }
}

private struct ZoomableStill: View {
    @Environment(Library.self) private var library
    let item: Photo
    let active: Bool
    @Binding var zooming: Bool
    let singleTap: () -> Void
    @State private var scale: CGFloat = 1
    @State private var anchorScale: CGFloat = 1
    @State private var offset: CGSize = .zero
    @State private var anchorOffset: CGSize = .zero
    @State private var loaded: UIImage?

    var body: some View {
        let file = library.mediaURL(item)
        GeometryReader { geo in
            ZStack {
                Color.clear
                if let loaded {
                    InteractiveImage(image: loaded, active: active)
                        .frame(width: geo.size.width, height: geo.size.height)
                        .scaleEffect(scale).offset(offset)
                } else {
                    Thumbnail(item: item, size: 512, mode: .fit)
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .clipped().contentShape(Rectangle())
            .gesture(MagnifyGesture().onChanged { value in
                scale = min(6, max(1, value.magnification * anchorScale))
                zooming = scale > 1
            }.onEnded { _ in
                anchorScale = scale
                offset = bounded(offset, geo.size)
                anchorOffset = offset
            })
            .highPriorityGesture(DragGesture().onChanged { value in
                offset = bounded(CGSize(width: anchorOffset.width + value.translation.width,
                                        height: anchorOffset.height + value.translation.height), geo.size)
            }.onEnded { _ in anchorOffset = offset }, isEnabled: scale > 1)
            .onTapGesture(count: 2) { location in
                withAnimation(.snappy) {
                    if scale > 1 { reset() }
                    else {
                        scale = 2.5
                        anchorScale = scale
                        offset = bounded(CGSize(width: (geo.size.width / 2 - location.x) * scale,
                                                height: (geo.size.height / 2 - location.y) * scale), geo.size)
                        anchorOffset = offset
                        zooming = true
                    }
                }
            }
            .onTapGesture(perform: singleTap)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(item.accessibilityText.isEmpty ? item.title : item.accessibilityText)
            .accessibilityIdentifier("viewer.image")
            .accessibilityValue("\(Int((scale * 100).rounded()))%")
            .accessibilityHidden(!active)
            .accessibilityAddTraits(.isImage)
            .accessibilityAction { singleTap() }
            .task(id: item.edit) {
                let photo = await PhotoRenderer.load(file, movie: false, edit: item.edit, size: 3000)
                if !Task.isCancelled { loaded = photo }
            }
            .onChange(of: active) { _, newValue in if !newValue { reset() } }
        }
    }
    private func bounded(_ next: CGSize, _ frame: CGSize) -> CGSize {
        let ratio = (loaded?.size.width ?? 1) / (loaded?.size.height ?? 1)
        let x = max(0, (min(frame.width, frame.height * ratio) * scale - frame.width) / 2)
        let y = max(0, (min(frame.height, frame.width / ratio) * scale - frame.height) / 2)
        return CGSize(width: min(x, max(-x, next.width)), height: min(y, max(-y, next.height)))
    }
    private func reset() {
        scale = 1
        anchorScale = 1
        offset = .zero
        anchorOffset = .zero
        zooming = false
    }
}

private struct InteractiveImage: UIViewRepresentable {
    let image: UIImage
    let active: Bool
    @MainActor final class Coordinator {
        let interaction = ImageAnalysisInteraction()
        var task: Task<Void, Never>?
        weak var previous: UIImage?
        deinit { task?.cancel() }
    }
    func makeCoordinator() -> Coordinator { Coordinator() }
    func makeUIView(context: Context) -> UIImageView {
        let view = UIImageView()
        view.contentMode = .scaleAspectFit
        view.isUserInteractionEnabled = true
        view.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        view.setContentCompressionResistancePriority(.defaultLow, for: .vertical)
        view.addInteraction(context.coordinator.interaction)
        return view
    }
    func updateUIView(_ view: UIImageView, context: Context) {
        let coordinator = context.coordinator
        view.image = image
        guard ImageAnalyzer.isSupported, active, image !== coordinator.previous else { return }
        coordinator.previous = image
        coordinator.task?.cancel()
        coordinator.interaction.analysis = nil
        coordinator.task = Task { @MainActor in
            let config = ImageAnalyzer.Configuration([.text, .machineReadableCode, .visualLookUp])
            let result = try? await ImageAnalyzer().analyze(image, configuration: config)
            guard !Task.isCancelled else { return }
            coordinator.interaction.analysis = result
            coordinator.interaction.preferredInteractionTypes = .automatic
        }
    }
}

private struct InfoPanel: View {
    @Environment(Library.self) private var library
    let item: Photo
    let actions: PhotoActions
    let close: () -> Void
    @State private var caption = ""
    @State private var categories = false
    @FocusState private var focused: Bool
    private var size: String {
        let url = library.mediaURL(item)
        let bytes = (try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
        return ByteCountFormatter.string(fromByteCount: Int64(bytes), countStyle: .file)
    }
    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                Color.clear.aspectRatio(1, contentMode: .fit)
                    .overlay { Thumbnail(item: item, size: 1400) }.clipped()
                    .contentShape(Rectangle()).onTapGesture(perform: close)
                    .accessibilityLabel("Return to Photo")
                VStack(spacing: 16) {
                    HStack {
                        TextField("Add a Caption", text: $caption, axis: .vertical)
                            .focused($focused).accessibilityIdentifier("info.caption")
                        if focused { Button("Done") { save(); focused = false } }
                    }.padding(16).background(Color(uiColor: .secondarySystemBackground), in: .rect(cornerRadius: 24))
                    metadata
                    if item.deletedAt == nil {
                        if let point = item.coordinate { GeoPreview(name: item.location, point: point) }
                        row(item.location.isEmpty ? "Add a location…" : item.location, route: .place)
                        row(item.keywords.isEmpty ? "Add keywords…" : item.keywords, route: .keywords)
                        HStack(spacing: 22) {
                            ForEach(1...5, id: \.self) { number in
                                Button {
                                    library.update([item.id]) { $0.rating = item.rating == number ? 0 : number }
                                } label: {
                                    Image(systemName: item.rating >= number ? "star.fill" : "star").foregroundStyle(.yellow)
                                }
                                .accessibilityLabel("\(number) Stars")
                                .accessibilityAddTraits(item.rating == number ? .isSelected : [])
                                .accessibilityIdentifier("info.rating.\(number)")
                            }
                        }.padding(.vertical, 7)
                        row(item.accessibilityText.isEmpty ? "Add an image description…" : item.accessibilityText, route: .description)
                        if item.visible && !item.isVideo {
                            Button {
                                focused = false
                                categories = true
                            } label: {
                                HStack {
                                    Label("Photo Categories", systemImage: "tag")
                                    Spacer()
                                    let count = (item.categoryLabels ?? CategoryLabels()).categories(for: item.originalTags).count
                                    if count > 0 { Text(String(count)).foregroundStyle(.secondary) }
                                    Image(systemName: "chevron.right").font(.caption).foregroundStyle(.secondary)
                                }
                                .padding(16).background(Color(uiColor: .secondarySystemBackground), in: .rect(cornerRadius: 24))
                            }.accessibilityIdentifier("info.categories")
                        }
                        let names = library.albums.filter { $0.items.contains(item.id) }.map(\.name)
                        if !names.isEmpty {
                            LabeledContent("In Albums", value: names.joined(separator: ", "))
                                .font(.subheadline).padding(.horizontal, 16)
                        }
                    }
                    if let sample = item.sample, let url = URL(string: sample.source) {
                        Link(destination: url) {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(sample.author).font(.subheadline.bold())
                                Text("Example media · Illustrative date and trip metadata").font(.caption).foregroundStyle(.secondary)
                            }.frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                }.padding(.horizontal, 16)
            }
            .padding(.bottom, 120)
        }
        .scrollDismissesKeyboard(.interactively)
        .onAppear { caption = item.caption }
        .sheet(isPresented: $categories) { PhotoCategoryEditor(item: item) }
        .onChange(of: focused) { _, editing in if !editing { save() } }
        .onDisappear(perform: save)
        .simultaneousGesture(DragGesture().onEnded { value in
            if value.startLocation.y < 400 && value.translation.height > 96 { close() }
        })
    }
    private var metadata: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text(item.dateTime)
                    Text((item.originalName as NSString).deletingPathExtension).foregroundStyle(.secondary)
                }
                Spacer()
                if item.deletedAt == nil { Button("Adjust") { actions.present(.time, for: [item]) } }
            }.padding(16)
            Divider()
            HStack {
                Text(item.cameraFacts?.camera ?? (item.isVideo ? "Video" : "No camera information"))
                Spacer()
                Text(item.originalName.lowercased().hasSuffix(".jpg") ? "JPEG" : (item.originalName as NSString).pathExtension.uppercased())
                    .font(.caption).padding(.horizontal, 7).padding(.vertical, 3)
                    .background(Color(uiColor: .tertiarySystemFill), in: .capsule)
            }.padding(.horizontal, 16).padding(.vertical, 11)
            Divider()
            VStack(alignment: .leading, spacing: 4) {
                Text(item.cameraFacts?.lens ?? (item.isVideo ? item.displayDuration.playbackLabel : "No lens information"))
                let pixels = Int((Double(item.width * item.height) / 1_000_000).rounded())
                let dimensions = "\(item.width) × \(item.height)"
                Text("\(pixels) MP • \(dimensions) • \(size)")
            }.foregroundStyle(.secondary).padding(.horizontal, 16).padding(.vertical, 10)
            Divider()
            HStack(spacing: 0) {
                let facts = item.cameraFacts?.values ?? Array(repeating: "–", count: 5)
                ForEach(0..<5, id: \.self) { index in
                    if index != 0 { Divider() }
                    Text(facts[index]).font(.caption).lineLimit(1).minimumScaleFactor(0.7)
                        .foregroundStyle(.secondary).frame(maxWidth: .infinity)
                }
            }.frame(height: 42)
        }
        .font(.subheadline)
        .background(Color(uiColor: .secondarySystemBackground), in: .rect(cornerRadius: 22))
    }
    private func row(_ text: String, route: PhotoActions.Route) -> some View {
        Button { actions.present(route, for: [item]) } label: {
            Text(text).font(.subheadline).padding(16).frame(maxWidth: .infinity, alignment: .leading)
                .background(Color(uiColor: .secondarySystemBackground), in: .rect(cornerRadius: 24))
        }
        .accessibilityIdentifier("info." + route.rawValue)
    }
    private func save() {
        guard caption != item.caption else { return }
        library.update([item.id]) { $0.caption = caption }
    }
}
