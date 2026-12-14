import SwiftUI

struct WallpaperSuggestions: View {
    @Environment(Library.self) private var library
    @State private var selected: Photo?

    var body: some View {
        let candidates = library.wallpaperSuggestions
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text("Choose a photo to frame for your Lock Screen. The time and date appear only in the preview.")
                    .font(.subheadline).foregroundStyle(.secondary)
                    .padding(.horizontal, 4).accessibilityIdentifier("wallpaper.instructions")
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 128, maximum: 240), spacing: 16)], spacing: 16) {
                    ForEach(candidates) { source in
                        Button { selected = source } label: {
                            Color.black.aspectRatio(WallpaperPlacement.aspect, contentMode: .fit)
                                .overlay { Thumbnail(item: source, size: 950) }
                                .overlay { ClockPreview() }
                                .clipShape(.rect(cornerRadius: 24))
                                .overlay { RoundedRectangle(cornerRadius: 24).strokeBorder(.gray.opacity(0.16)) }
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(source.accessibilityText.isEmpty ? source.title : source.accessibilityText)
                        .accessibilityIdentifier("wallpaper.source." + source.id)
                    }
                }
                if candidates.isEmpty {
                    ContentUnavailableView("No Suggestions", systemImage: "photo.on.rectangle.angled",
                                           description: Text("Add a photo to your library to get started."))
                }
            }
            .padding(20)
        }
        .navigationTitle("Wallpaper Suggestions")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarVisibility(.visible, for: .navigationBar)
        .sheet(item: $selected) { photo in
            WallpaperEditor(source: photo)
        }
    }
}

private struct ClockPreview: View {
    private let now = Date.now

    var body: some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            VStack(spacing: 0) {
                Text(now.formatted(.dateTime.weekday(.wide).month(.abbreviated).day()))
                    .font(.system(size: width * 0.047, weight: .semibold))
                Text(now, style: .time)
                    .font(.system(size: width * 0.21, weight: .bold, design: .rounded))
                    .tracking(-width * 0.009)
                    .lineLimit(1).minimumScaleFactor(0.7)
            }
            .frame(maxWidth: .infinity)
            .padding(.top, width * 0.24)
            .foregroundStyle(.white)
            .shadow(color: .black.opacity(0.25), radius: 10, y: 2)
        }
        .allowsHitTesting(false).accessibilityHidden(true)
    }
}

private struct WallpaperEditor: View {
    @Environment(Library.self) private var library
    @Environment(\.dismiss) private var dismiss
    let source: Photo

    @State private var image: UIImage?
    @State private var placement = WallpaperPlacement()
    @State private var dim: Double = 0
    @GestureState private var drag = CGSize.zero
    @GestureState private var pinch: CGFloat = 1
    @State private var failed = false
    @State private var saved = false
    @State private var problem: String?
    @State private var payload: SharedItems?
    @State private var temporaryFile: URL?
    @State private var busy = false

    private var ready: Bool { image != nil && !busy && library.canRenderWallpaper(from: source) }

    var body: some View {
        NavigationStack {
            VStack(spacing: 12) {
                if failed || !library.canRenderWallpaper(from: source) {
                    ContentUnavailableView("Photo Unavailable", systemImage: "photo.badge.exclamationmark")
                } else if let image {
                    preview(image)
                        .padding(.horizontal, 18)
                    controls(image)
                } else {
                    ProgressView("Loading Photo")
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            .padding(.vertical, 10)
            .navigationTitle("Frame Wallpaper").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(role: .cancel) { dismiss() }
                        .accessibilityIdentifier("wallpaper.close")
                }
                ToolbarItemGroup(placement: .topBarTrailing) {
                    Button("Share Image", systemImage: "square.and.arrow.up") { prepare(share: true) }
                        .accessibilityIdentifier("wallpaper.share")
                        .disabled(!ready)
                    Button("Save Copy") { prepare(share: false) }
                        .accessibilityIdentifier("wallpaper.save")
                        .disabled(!ready)
                }
            }
            .interactiveDismissDisabled(busy)
        }
        .task {
            let loaded = await PhotoRenderer.load(library.mediaURL(source), movie: false, edit: source.edit, size: 4096)
            guard !Task.isCancelled else { return }
            image = loaded
            failed = loaded == nil
        }
        .sheet(item: $payload, onDismiss: cleanUp) { data in
            SystemShare(payload: data) { success in
                if success { library.update([source.id]) { $0.shared = .now } }
                payload = nil
            }
        }
        .alert("Saved to OpenPhotos", isPresented: $saved) {
            Button("Done") { dismiss() }
        } message: {
            Text("Your 1170 × 2535 wallpaper is in Library. The original is unchanged.")
        }
        .alert("Couldn’t Prepare Image", isPresented: Binding(get: { problem != nil }, set: { if !$0 { problem = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(problem ?? "")
        }
    }

    private func preview(_ image: UIImage) -> some View {
        GeometryReader { geometry in
            let available = geometry.size
            let side = max(1, min(available.width, available.height * WallpaperPlacement.aspect))
            let frame = CGSize(width: side, height: side / WallpaperPlacement.aspect)
            let live = placement.resized(to: placement.zoom * pinch, source: image.size)
                .dragged(drag, in: frame, source: image.size)
            let rect = live.imageRect(image.size, in: frame)
            Color.black
                .frame(width: frame.width, height: frame.height)
                .overlay(alignment: .topLeading) {
                    Image(uiImage: image).resizable()
                        .frame(width: rect.width, height: rect.height)
                        .offset(x: rect.minX, y: rect.minY)
                }
                .overlay(Color.black.opacity(dim))
                .overlay { ClockPreview() }
                .clipShape(.rect(cornerRadius: side * 0.13))
                .contentShape(.rect(cornerRadius: side * 0.13))
                .gesture(DragGesture(minimumDistance: 4)
                    .updating($drag) { value, delta, _ in delta = value.translation }
                    .onEnded { value in placement = placement.dragged(value.translation, in: frame, source: image.size) })
                .simultaneousGesture(MagnifyGesture()
                    .updating($pinch) { value, scale, _ in scale = value.magnification }
                    .onEnded { value in
                        placement = placement.resized(to: placement.zoom * value.magnification, source: image.size)
                    })
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Wallpaper preview")
                .accessibilityValue(framingValue)
                .accessibilityIdentifier("wallpaper.preview")
                .accessibilityHint("Drag to reposition. Pinch to zoom.")
                .accessibilityAction(named: "Move left") { shift(-1, 0, image: image, frame: frame) }
                .accessibilityAction(named: "Move right") { shift(1, 0, image: image, frame: frame) }
                .accessibilityAction(named: "Move up") { shift(0, -1, image: image, frame: frame) }
                .accessibilityAction(named: "Move down") { shift(0, 1, image: image, frame: frame) }
                .position(x: available.width / 2, y: available.height / 2)
        }
    }

    private var framingValue: String {
        let x = Int((placement.focus.x * 100).rounded())
        let y = Int((placement.focus.y * 100).rounded())
        return "\(Int((placement.zoom * 100).rounded()))% zoom, centered at \(x)% across, \(y)% down"
    }

    private func shift(_ dx: CGFloat, _ dy: CGFloat, image: UIImage, frame: CGSize) {
        let delta = CGSize(width: frame.width * dx * 0.05, height: frame.height * dy * 0.05)
        placement = placement.dragged(delta, in: frame, source: image.size)
    }

    private func controls(_ image: UIImage) -> some View {
        VStack(spacing: 10) {
            HStack {
                Image(systemName: "minus.magnifyingglass")
                Slider(value: Binding(get: { placement.zoom }, set: {
                    placement = placement.resized(to: $0, source: image.size)
                }), in: WallpaperPlacement.zoomRange)
                .accessibilityLabel("Zoom").accessibilityIdentifier("wallpaper.zoom")
                Image(systemName: "plus.magnifyingglass")
            }
            HStack {
                Image(systemName: "sun.max")
                Slider(value: $dim, in: 0...0.65)
                    .accessibilityLabel("Dim Wallpaper").accessibilityIdentifier("wallpaper.dim")
                Image(systemName: "moon")
            }
            Button("Reset", systemImage: "arrow.counterclockwise") {
                placement = WallpaperPlacement()
                dim = 0
            }
            .frame(minHeight: 44)
            .disabled(placement == WallpaperPlacement() && dim == 0)
            .accessibilityIdentifier("wallpaper.reset")
        }
        .padding(.horizontal, 30).frame(maxWidth: 540)
    }

    private func prepare(share: Bool) {
        guard let image, ready else { return }
        busy = true
        defer { busy = false }
        do {
            let bytes = try placement.jpeg(image: image, dim: dim)
            guard library.canRenderWallpaper(from: source) else { throw MediaError.unavailable }
            if share {
                let url = URL.temporaryDirectory.appendingPathComponent("OpenPhotos-\(UUID().uuidString).jpg")
                try bytes.write(to: url, options: [.atomic, .completeFileProtection])
                temporaryFile = url
                payload = SharedItems(urls: [url], photoIDs: [source.id])
            } else {
                try library.saveWallpaper(bytes, from: source)
                saved = true
            }
        } catch {
            problem = error.localizedDescription
        }
    }

    private func cleanUp() {
        if let file = temporaryFile { SharedItems(urls: [file], photoIDs: []).cleanUp() }
        temporaryFile = nil
    }
}
