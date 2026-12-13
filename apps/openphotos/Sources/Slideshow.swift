import SwiftUI

struct Slideshow: View {
    @Environment(Library.self) private var library
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var phase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var photos: [Photo]
    @State private var memory: Album?
    @State private var index = 0
    @State private var playing = true
    @State private var controls = true
    @State private var settings: MemorySettings
    @State private var title: String
    @State private var titleDialog = false
    @State private var save = false
    private let appearance: ColorScheme
    @State private var picker = false
    @State private var deleting = false
    @State private var musicPicker = false
    @State private var audio = MusicPlayer()
    @State private var playbackLoop = 0
    @State private var loadedMovie: String?
    @State private var movie = MoviePlayer()
    @State private var exporting: SharedItems?
    @State private var image: UIImage?
    @State private var sharing = false

    init(items: [Photo], memory: Album?, appearance: ColorScheme) {
        self.appearance = appearance
        _photos = State(initialValue: items)
        _memory = State(initialValue: memory)
        _title = State(initialValue: memory?.name ?? items.last?.dateLabel ?? "Slideshow")
        _settings = State(initialValue: memory?.playback ?? MemorySettings())
    }

    private var running: Bool {
        playing && phase == .active && !titleDialog && !picker && !sharing && !musicPicker && !deleting
    }
    private struct MusicState: Equatable {
        var track: Music
        var muted: Bool
        var active: Bool
    }
    private var musicState: MusicState {
        return MusicState(track: settings.music, muted: settings.muted, active: running)
    }
    private var look: Look { settings.look }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            if photos.indices.contains(index) {
                let item = photos[index]
                if !item.isVideo, let image {
                    Color.clear.ignoresSafeArea()
                        .overlay {
                            Image(uiImage: image).resizable().scaledToFill()
                                .scaleEffect(1.2).blur(radius: 36, opaque: true)
                                .overlay(Color.black.opacity(0.32))
                        }
                        .ignoresSafeArea().clipped().allowsHitTesting(false).accessibilityHidden(true)
                }
                Group {
                    if item.isVideo { PlayerSurface(player: movie.player) }
                    else if let image { Image(uiImage: image).resizable().scaledToFit().ignoresSafeArea(edges: .horizontal) }
                    else { Thumbnail(item: item, size: 1440, mode: .fit) }
                }
                .id(item.id).transaction { if reduceMotion { $0.animation = nil } }
                .transition(.opacity)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .contentShape(Rectangle()).onTapGesture { controls.toggle() }
                .gesture(DragGesture().onEnded { event in
                    if event.translation.width < -45 { advance(1) }
                    if event.translation.width > 45 { advance(-1) }
                    if event.translation.height > 120 { dismiss() }
                })
                .task(id: "\(item.id)-\(look.rawValue)") {
                    if !item.isVideo {
                        var edit = item.edit
                        if look != .original { edit.look = look }
                        let loaded = await PhotoRenderer.load(library.mediaURL(item), movie: false, edit: edit, size: 1800)
                        if !Task.isCancelled { withAnimation(.easeInOut(duration: 0.4)) { image = loaded } }
                    }
                }
                .task(id: "\(item.id)-\(settings.duration)-\(running)-\(playbackLoop)") {
                    guard !Task.isCancelled else { return }
                    if item.isVideo && loadedMovie != item.id {
                        movie.muted = settings.muted
                        movie.open(library.mediaURL(item), duration: item.displayDuration, autoplay: false)
                        loadedMovie = item.id
                    }
                    guard running else { movie.pause(); return }
                    if item.isVideo { movie.play() }
                    let remaining = item.isVideo ? max(0.05, item.displayDuration - movie.position) : settings.duration
                    do { try await Task.sleep(for: .seconds(remaining)) } catch { return }
                    if !Task.isCancelled { advance(1) }
                }
                if controls { chrome(item) }
            } else {
                ContentUnavailableView("No Photos", systemImage: "photo")
                CircleControl("Close", "xmark") { dismiss() }.frame(maxHeight: .infinity, alignment: .top)
            }
        }
        .preferredColorScheme(.dark)
        .statusBarHidden(!controls)
        .onChange(of: musicState, initial: true) { _, state in
            do { try audio.update(song: state.track, active: state.active, muted: state.muted) }
            catch { library.message = error.localizedDescription }
            if movie.muted != settings.muted { movie.toggleMuted() }
        }
        .onDisappear {
            movie.stop()
            loadedMovie = nil
            audio.stop()
        }
        .fullScreenCover(isPresented: $musicPicker) {
            if photos.indices.contains(index) {
                let item = photos[index]
                let preview = item.isVideo ? photos.first(where: { !$0.isVideo }) ?? item : item
                MemoryMixer(photo: preview, song: settings.music, look: settings.look, appearance: appearance) { song, look in
                    if settings.music != song && song != .none { settings.muted = false }
                    settings.music = song
                    settings.look = look
                }
            }
        }
        .fullScreenCover(isPresented: $picker) {
            SlideOrder(photos: photos) { ordered in
                if ordered.first?.id != photos[index].id { image = nil }
                movie.stop()
                loadedMovie = nil
                index = 0
                photos = ordered
                playbackLoop += 1
            }
        }
        .sheet(item: $exporting, onDismiss: { sharing = false }) { value in
            SystemShare(payload: value) { success in
                if success { library.update(value.photoIDs) { $0.shared = .now } }
            }
        }
        .alert(save ? "Save Memory" : "Edit Title", isPresented: $titleDialog) {
            TextField("Title", text: $draftTitle)
            Button("Save") {
                let next = draftTitle.trimmingCharacters(in: .whitespacesAndNewlines)
                title = next.isEmpty ? "Untitled" : next
                if save { saveMemory() }
            }
            Button("Cancel", role: .cancel) {}
        }
        .confirmationDialog("Delete Memory?", isPresented: $deleting, titleVisibility: .visible) {
            Button("Delete Memory", role: .destructive) {
                if let memory, library.change({ $0.albums.removeAll { $0.id == memory.id } }) { dismiss() }
            }
        } message: { Text("All the photos and videos will stay in your library.") }
    }
    @State private var draftTitle = ""

    private func saveMemory() {
        var updated = memory ?? Album(name: title, items: [], memory: true)
        updated.name = title
        let visible = Set(library.visible.map(\.id))
        let kept = updated.items.filter { !visible.contains($0) }
        updated.items = kept + photos.map(\.id)
        updated.playback = settings
        if library.change({ next in
            if let i = next.albums.firstIndex(where: { $0.id == updated.id }) { next.albums[i] = updated }
            else { next.albums.append(updated) }
        }) { memory = updated }
    }

    private func chrome(_ item: Photo) -> some View {
        ZStack {
            VStack(spacing: 12) {
                HStack {
                    CircleControl("Close", "chevron.left") { dismiss() }
                        .accessibilityIdentifier("slideshow.close")
                    Spacer()
                    if memory != nil {
                        Text(title).font(.headline).lineLimit(1).shadow(radius: 3)
                        Spacer()
                    }
                    HStack(spacing: 0) {
                        Button {
                            settings.muted.toggle()
                        } label: {
                            Image(systemName: settings.muted ? "speaker.slash.fill" : "speaker.wave.2.fill")
                                .frame(width: 48, height: 44).contentShape(Rectangle())
                        }.accessibilityLabel(settings.muted ? "Unmute" : "Mute")
                            .accessibilityIdentifier("slideshow.mute")
                        options(item)
                    }.font(.body.weight(.medium)).buttonStyle(.plain)
                        .glassEffect(.regular, in: .capsule)
                }.padding(.horizontal, 16)
                Spacer()
                Filmstrip(items: photos, focused: Binding(get: { item.id }, set: { id in
                    guard let next = photos.firstIndex(where: { $0.id == id }), next != index else { return }
                    advance(next - index)
                }))
                .padding(.vertical, 5)
                .accessibilityValue("Slide \(index + 1) of \(photos.count)")
                .accessibilityAdjustableAction { change in
                    switch change {
                    case .increment: advance(1)
                    case .decrement: advance(-1)
                    @unknown default: break
                    }
                }
                HStack {
                    CircleControl("Memory Mixes", "music.note.list", size: 50) { musicPicker = true }
                        .accessibilityIdentifier("slideshow.music")
                    Spacer()
                    CircleControl("Manage Photos", "square.grid.2x2.fill", size: 50) { picker = true }
                        .accessibilityIdentifier("slideshow.manage")
                }.padding(.horizontal, 22)
            }
            .padding(.vertical, 8)
            CircleControl(playing ? "Pause" : "Play", playing ? "pause.fill" : "play.fill", size: 62) {
                playing.toggle()
            }.accessibilityIdentifier("slideshow.play")
        }
        .tint(.white)
    }

    private func options(_ item: Photo) -> some View {
        Menu {
            Button("Share", systemImage: "square.and.arrow.up") { share() }
            let favorite = library.photo(item.id)?.favorite == true
            Button(favorite ? "Remove from Favorites" : "Add to Favorites",
                   systemImage: favorite ? "heart.slash" : "heart") {
                library.update([item.id]) { $0.favorite.toggle() }
            }
            Button("Manage Photos", systemImage: "photo.stack") { picker = true }
                .accessibilityIdentifier("slideshow.organize")
            Button("Edit Title", systemImage: "pencil") { save = false; draftTitle = title; titleDialog = true }
            if !photos.contains(where: \.hidden) {
                Button(memory == nil ? "Save Memory" : "Update Memory", systemImage: "bookmark") {
                    save = true; draftTitle = title; titleDialog = true
                }
            }
            Section {
                Toggle("Loop", systemImage: "repeat", isOn: $settings.loop)
                    .menuActionDismissBehavior(.enabled)
                Menu {
                    Picker("Slide Duration", selection: $settings.duration) {
                        ForEach([2.0, 4, 6, 10], id: \.self) { seconds in Text("\(Int(seconds)) seconds").tag(seconds) }
                    }
                } label: {
                    Label("\(Int(settings.duration)) seconds", systemImage: "timer")
                }
            }
            if memory != nil {
                Button("Delete Memory", systemImage: "trash", role: .destructive) { deleting = true }
            }
        } label: {
            Image(systemName: "ellipsis").frame(width: 48, height: 44).contentShape(Rectangle())
        }.accessibilityLabel("More")
            .accessibilityValue(settings.loop ? "Loop On" : "Loop Off")
            .accessibilityIdentifier("slideshow.more")
    }
    private func styled(_ photo: Photo, look: Look) -> Photo {
        var output = photo
        if look != .original && !photo.isVideo { output.edit.look = look }
        return output
    }
    private func share() {
        sharing = true
        Task {
            var urls: [URL] = []
            do {
                for photo in photos {
                    let output = styled(photo, look: look)
                    urls.append(try await PhotoRenderer.shareURL(library.mediaURL(photo), item: output))
                }
                exporting = SharedItems(urls: urls, photoIDs: Set(photos.map(\.id)))
            } catch {
                SharedItems(urls: urls, photoIDs: []).cleanUp()
                sharing = false
                library.message = error.localizedDescription
            }
        }
    }
    private func advance(_ direction: Int) {
        guard !photos.isEmpty else { return }
        if !settings.loop && index == photos.count - 1 && direction > 0 { playing = false; return }
        movie.stop()
        loadedMovie = nil
        playbackLoop += 1
        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.3)) {
            if photos.count > 1 { image = nil }
            index = (photos.count + index + direction) % photos.count
        }
    }
}
