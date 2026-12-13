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
        Self(song: .Stillwater, look: .vividWarm),
        Self(song: .Footsteps, look: .vivid),
        Self(song: .BlueHour, look: .dramaticCool),
        Self(song: .Stillwater, look: .warmFade),
        Self(song: .BlueHour, look: .noir),
        Self(song: .Footsteps, look: .dramaticWarm)
    ]

    func preview(_ photo: Photo) -> Photo {
        var result = photo
        if !result.isVideo && look != .original { result.edit.look = look }
        return result
    }
}

struct MemoryMixer: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var phase
    @State private var player = MusicPlayer()
    @State private var page: Int
    @State private var cards: [MixChoice]
    @State private var music = false
    @State private var looks = false
    @State private var audioError: String?
    private let photo: Photo
    private let initial: MixChoice
    private let appearance: ColorScheme
    private let confirm: (Music, Look) -> Void

    init(photo: Photo, song: Music, look: Look, appearance: ColorScheme,
         confirm: @escaping (Music, Look) -> Void) {
        self.photo = photo
        self.appearance = appearance
        self.confirm = confirm
        let current = MixChoice(song: song, look: look)
        initial = current
        var options = photo.isVideo
            ? Music.allCases.map { MixChoice(song: $0, look: .original) }
            : MixChoice.presets
        if !options.contains(current) { options.insert(current, at: 0) }
        _cards = State(initialValue: options)
        _page = State(initialValue: options.firstIndex(of: current) ?? 0)
    }

    private var choice: MixChoice { cards[page] }

    var body: some View {
        VStack(spacing: 10) {
            header
            TabView(selection: $page) {
                ForEach(cards.indices, id: \.self) { index in
                    panel(cards[index]).tag(index)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .always))
            .accessibilityIdentifier("mix.pages")
            footer
        }
        .padding(.vertical, 6)
        .background(Color.black.ignoresSafeArea())
        .preferredColorScheme(.dark)
        .sheet(isPresented: $music) {
            SoundtrackPicker(song: $cards[page].song)
        }
        .sheet(isPresented: $looks) {
            MemoryLooks(photo: photo, initial: choice.look) { updated in cards[page].look = updated }
                .environment(\.colorScheme, appearance)
                .presentationBackground(appearance == .dark ? Color.black : Color.white)
                .preferredColorScheme(appearance)
        }
        .onChange(of: phase) { _, _ in previewAudio() }
        .onChange(of: choice.song, initial: true) { _, _ in previewAudio() }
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

    private func panel(_ mix: MixChoice) -> some View {
        ZStack(alignment: .bottom) {
            Color(white: 0.12)
                .overlay {
                    Thumbnail(item: mix.preview(photo), size: 420)
                        .scaleEffect(1.16).blur(radius: 34, opaque: true).brightness(-0.19)
                }
                .overlay {
                    Thumbnail(item: mix.preview(photo), size: 1500, mode: .fit)
                        .padding(.vertical, 36)
                }
            LinearGradient(colors: [.clear, .black.opacity(0.46)],
                           startPoint: .top, endPoint: .bottom).frame(height: 100)
            if !photo.isVideo && !MixChoice.presets.contains(mix) {
                Text("Custom").font(.caption2.bold()).textCase(.uppercase)
                    .padding(.horizontal, 9).padding(.vertical, 5)
                    .background(.thinMaterial, in: .capsule)
                    .padding(.bottom, 47).accessibilityIdentifier("mix.custom")
            }
        }
        .clipShape(.rect(cornerRadius: 19)).padding(.horizontal, 19)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("\(mix.song.label), \(mix.look.memoryName)")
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
                        Text(photo.isVideo ? choice.song.detail : choice.look.memoryName)
                            .font(.caption).foregroundStyle(.secondary)
                    }.lineLimit(1).minimumScaleFactor(0.7)
                }.contentShape(Rectangle())
            }.buttonStyle(.plain).accessibilityIdentifier("mix.tracks")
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
        do { try player.update(song: choice.song, active: phase == .active, muted: false) }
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
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 14), count: 3), spacing: 20) {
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
                                                .font(.title2).shadow(radius: 2).padding(5)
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
                }.padding(.horizontal, 20).padding(.vertical, 12)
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
    }
}
