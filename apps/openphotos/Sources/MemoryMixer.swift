import SwiftUI

private extension Look {
    static let memoryOptions: [Look] = [
        .original, .mono, .noir,
        .vivid, .fade, .dramatic,
        .vividWarm, .warmFade, .dramaticWarm,
        .vividCool, .coolFade, .dramaticCool
    ]

    var memoryName: String {
        switch self {
        case .original: "Original"
        case .mono: "B&W Film"
        case .noir: "Noir Film"
        case .vivid: "Bright"
        case .dramatic: "Contrast"
        case .vividWarm: "Warm Bright"
        case .dramaticWarm: "Warm Contrast"
        case .vividCool: "Cool Bright"
        case .dramaticCool: "Cool Contrast"
        case .fade, .warmFade, .coolFade, .silvertone: rawValue
        }
    }
}

/// Changes here are local to the preview until the user accepts the whole mix.
private struct MixChoice: Equatable {
    var song: Music
    var look: Look

    static let presets = [
        Self(song: .none, look: .original),
        Self(song: .BlueHour, look: .dramatic),
        Self(song: .Stillwater, look: .vividWarm),
        Self(song: .Footsteps, look: .vivid),
        Self(song: .BlueHour, look: .dramaticCool),
        Self(song: .Stillwater, look: .warmFade),
        Self(song: .BlueHour, look: .noir),
        Self(song: .Footsteps, look: .dramaticWarm)
    ]

    func preview(_ photo: Photo) -> Photo {
        photo.inMemory(look)
    }
}

struct MemoryMixer: View {
    @Environment(Library.self) private var library
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var phase
    @State private var player = MusicPlayer()
    @State private var page: Int
    @State private var cards: [MixChoice]
    @State private var music = false
    @State private var audition: Music?
    @State private var looks = false
    @State private var audioError: String?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @GestureState private var drag: CGFloat = 0
    private let previews: [Photo]
    private let closeUp: Bool
    @State private var previewIndex: Int
    private var photo: Photo { previews[previewIndex] }
    private let initial: MixChoice
    private let appearance: ColorScheme
    private let confirm: (Music, Look) -> Void

    init(photos: [Photo], current: Photo, song: Music, look: Look, closeUp: Bool, appearance: ColorScheme,
         confirm: @escaping (Music, Look) -> Void) {
        let stills = photos.filter { !$0.isVideo }
        let candidates = stills.isEmpty ? [current] : stills
        self.previews = candidates
        self.closeUp = closeUp
        _previewIndex = State(initialValue: candidates.firstIndex(where: { $0.id == current.id }) ?? 0)
        self.appearance = appearance
        self.confirm = confirm
        let saved = MixChoice(song: song, look: look)
        initial = saved
        var options = stills.isEmpty
            ? Music.builtIns.map { MixChoice(song: $0, look: .original) }
            : MixChoice.presets
        if !options.contains(saved) { options.insert(saved, at: 0) }
        _cards = State(initialValue: options)
        _page = State(initialValue: options.firstIndex(of: saved) ?? 0)
    }

    private var choice: MixChoice { cards[page] }
    private var previewSong: Music { audition ?? choice.song }

    var body: some View {
        VStack(spacing: 10) {
            header
            deck
            footer
        }
        .padding(.vertical, 4)
        .background(Color.black.ignoresSafeArea())
        .environment(\.colorScheme, .dark)
        .sheet(isPresented: $music, onDismiss: { audition = nil }) {
            SoundtrackPicker(song: Binding(get: { previewSong }, set: { audition = $0 }),
                             active: Set(cards.map(\.song) + [initial.song])) { saved in
                cards[page].song = saved
            }
            .preferredColorScheme(appearance)
        }
        .sheet(isPresented: $looks) {
            MemoryLooks(photo: photo, initial: choice.look) { updated in cards[page].look = updated }
                .environment(\.colorScheme, appearance)
                .presentationBackground(appearance == .dark ? Color.black : Color.white)
                .preferredColorScheme(appearance)
        }
        .onChange(of: phase) { _, _ in previewAudio() }
        .onChange(of: previewSong, initial: true) { _, _ in previewAudio() }
        .onDisappear { player.stop() }
        .alert("Music unavailable", isPresented: Binding(get: { audioError != nil },
                                                         set: { if !$0 { audioError = nil } })) {
            Button("OK", role: .cancel) {}
        } message: { Text(audioError ?? "") }
    }

    private var header: some View {
        HStack {
            CircleControl("Cancel", "xmark") { dismiss() }.accessibilityIdentifier("mix.cancel")
            Spacer()
            Text("Memory Mixes").font(.headline)
            Spacer()
            CircleControl("Apply Mix", "checkmark") {
                confirm(choice.song, choice.look)
                dismiss()
            }.accessibilityIdentifier("mix.save")
        }
        .padding(.horizontal, 16)
    }

    private var deck: some View {
        GeometryReader { pageFrame in
            let width = max(1, pageFrame.size.width - min(62, pageFrame.size.width * 0.16))
            let stride = width + 10
            let neighbors = max(page - 1, 0)...min(page + 1, cards.count - 1)
            ZStack {
                ForEach(neighbors, id: \.self) { position in
                    panel(cards[position])
                        .frame(width: width)
                        .offset(x: CGFloat(position - page) * stride + drag)
                        .allowsHitTesting(position == page)
                        .accessibilityHidden(position != page)
                }
            }
            .frame(width: pageFrame.size.width, height: pageFrame.size.height)
            .contentShape(Rectangle())
            .clipped()
            .simultaneousGesture(DragGesture(minimumDistance: 10)
                .updating($drag) { value, offset, _ in
                    let dx = value.translation.width
                    guard abs(dx) > abs(value.translation.height) else { return }
                    let boundary = (page == 0 && dx > 0) || (page == cards.count - 1 && dx < 0)
                    offset = boundary ? dx * 0.25 : min(stride, max(-stride, dx))
                }
                .onEnded { value in
                    let dx = value.predictedEndTranslation.width
                    if abs(value.translation.width) > abs(value.translation.height), abs(dx) > 45 {
                        move(to: page + (dx < 0 ? 1 : -1))
                    }
                })
            .overlay(alignment: .bottom) { pagePicker }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("mix.pages")
    }

    private var pagePicker: some View {
        HStack(spacing: 0) {
            ForEach(cards.indices, id: \.self) { position in
                Button { move(to: position) } label: {
                    Circle().fill(.white.opacity(position == page ? 1 : 0.35))
                        .frame(width: 7, height: 7)
                        .frame(width: 19, height: 40)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Mix \(position + 1), \(cards[position].song.label)")
                .accessibilityAddTraits(position == page ? .isSelected : [])
                .accessibilityIdentifier("mix.page.\(position + 1)")
            }
        }
    }

    private func move(to position: Int) {
        guard cards.indices.contains(position), page != position else { return }
        withAnimation(reduceMotion ? nil : .snappy(duration: 0.3)) { page = position }
    }

    private func panel(_ mix: MixChoice) -> some View {
        ZStack(alignment: .bottom) {
            Button {
                previewIndex = (previewIndex + 1) % previews.count
            } label: {
                MemoryStill(item: mix.preview(photo), closeUp: closeUp, card: true)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(previews.count > 1 ? "Preview next photo" : "Photo")
            .accessibilityValue("\(photo.title), \(previewIndex + 1) of \(previews.count)")
            .accessibilityIdentifier("mix.preview.\(photo.id)")
            .disabled(previews.count == 1)
            LinearGradient(colors: [.clear, .black.opacity(0.3)],
                           startPoint: .top, endPoint: .bottom)
                .frame(height: 90).allowsHitTesting(false)
            if !photo.isVideo && !MixChoice.presets.contains(mix) {
                Text("Custom").font(.caption2.bold()).textCase(.uppercase)
                    .padding(.horizontal, 9).padding(.vertical, 5)
                    .background(.thinMaterial, in: .capsule)
                    .padding(.bottom, 47).accessibilityIdentifier("mix.custom")
            }
        }
        .clipShape(.rect(cornerRadius: 13))
    }

    private var footer: some View {
        HStack(spacing: 10) {
            Button { music = true } label: {
                HStack {
                    Image(systemName: choice.song == .none ? "music.note" : "waveform")
                        .font(.title3.weight(.semibold))
                        .frame(width: 44, height: 44)
                        .background(choice.song.color.gradient, in: .rect(cornerRadius: 6))
                    VStack(alignment: .leading, spacing: 2) {
                        Text(choice.song.label).font(.subheadline.bold())
                        if choice.song != .none && !photo.isVideo {
                            Text(choice.song.detail).font(.caption2)
                        }
                        Label(photo.isVideo ? choice.song.detail : choice.look.memoryName,
                              systemImage: photo.isVideo ? "waveform" : "camera.filters")
                            .font(.caption2).foregroundStyle(.secondary)
                    }.lineLimit(1).minimumScaleFactor(0.7)
                }.contentShape(Rectangle())
            }.buttonStyle(.plain).accessibilityIdentifier("mix.tracks")
                .accessibilityValue(choice.song.label)
            Spacer(minLength: 0)
            CircleControl("Restore Initial Mix", "arrow.counterclockwise") { cards[page] = initial }
                .disabled(choice == initial).accessibilityIdentifier("mix.reset")
            if !photo.isVideo {
                CircleControl("Memory Looks", "camera.filters") { looks = true }
                    .accessibilityIdentifier("mix.looks")
            }
        }.padding(.horizontal, 22)
    }

    private func previewAudio() {
        do { try player.update(song: previewSong, root: library.root, active: phase == .active, muted: false) }
        catch { audioError = error.localizedDescription }
    }
}

struct MemoryLooks: View {
    @Environment(\.dismiss) private var dismiss
    let photo: Photo
    @State private var draft: Look
    private let options: [Look]
    let apply: (Look) -> Void

    init(photo: Photo, initial: Look, apply: @escaping (Look) -> Void) {
        self.photo = photo
        self.apply = apply
        // Older saved mixes can still point to the editor's Silvertone filter.
        options = Look.memoryOptions.contains(initial) ? Look.memoryOptions : Look.memoryOptions + [initial]
        _draft = State(initialValue: initial)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 14), count: 3), spacing: 25) {
                    ForEach(options) { style in
                        Button { draft = style } label: {
                            VStack(spacing: 6) {
                                Color.clear.aspectRatio(1, contentMode: .fit)
                                    .overlay {
                                        Thumbnail(item: MixChoice(song: .none, look: style).preview(photo), size: 400)
                                    }
                                    .clipShape(.rect(cornerRadius: 13))
                                    .overlay(alignment: .bottomTrailing) {
                                        if draft == style {
                                            Image(systemName: "checkmark.circle.fill")
                                                .symbolRenderingMode(.palette)
                                                .foregroundStyle(.white, .blue)
                                                .font(.system(size: 23, weight: .medium))
                                                .background(.white, in: .circle)
                                                .overlay(Circle().stroke(.white, lineWidth: 1.5))
                                                .shadow(radius: 2).padding(6)
                                        }
                                    }
                                Text(style.memoryName).font(.caption.weight(.medium))
                                    .multilineTextAlignment(.center).lineLimit(2).minimumScaleFactor(0.75)
                            }.contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(style.memoryName)
                        .accessibilityIdentifier("look.\(style.rawValue)")
                        .accessibilityAddTraits(draft == style ? .isSelected : [])
                    }
                }.padding(.horizontal, 20).padding(.vertical, 5)
            }
            .navigationTitle("Memory Looks").navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(role: .cancel) { dismiss() }.accessibilityIdentifier("look.cancel")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(role: .confirm) { apply(draft); dismiss() }.accessibilityIdentifier("look.save")
                }
            }
        }.presentationDetents([.large])
            .presentationDragIndicator(.hidden)
    }
}
