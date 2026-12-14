import SwiftUI
import AVFAudio

struct MemorySettings: Codable, Hashable, Sendable {
    var look: Look = .original
    var music: Music = .none
    var loop = false
    var muted = true
    var duration: Double = 4
    // Optional for catalogs saved before photo framing was selectable.
    var fillFrame: Bool?
    var closeUp: Bool {
        get { fillFrame ?? true }
        set { fillFrame = newValue }
    }
}

enum Music: String, Identifiable, CaseIterable, Codable, Sendable {
    case none, Stillwater, Footsteps, BlueHour
    var id: Self { self }
    var label: String {
        switch self {
        case .none: "No Music"
        case .BlueHour: "Blue Hour"
        default: rawValue
        }
    }
    var detail: String {
        switch self {
        case .none: "Hear just the videos"
        case .Stillwater: "Warm · 72 BPM"
        case .Footsteps: "Bright · 100 BPM"
        case .BlueHour: "Reflective · 84 BPM"
        }
    }
    var color: Color {
        switch self {
        case .none: .gray
        case .Stillwater: .teal
        case .Footsteps: .orange
        case .BlueHour: .indigo
        }
    }
}

@MainActor
final class MusicPlayer {
    private var player: AVAudioPlayer?
    private var current: Music = .none

    func update(song: Music, active: Bool, muted: Bool) throws {
        if song != current {
            stop()
            if song != .none {
                guard let url = Bundle.main.photoResource(song.rawValue + ".m4a") else {
                    throw CocoaError(.fileNoSuchFile)
                }
                let next = try AVAudioPlayer(contentsOf: url)
                next.numberOfLoops = -1
                next.volume = 0.5
                player = next
                current = song
            }
        }
        if active && !muted { player?.play() } else { player?.pause() }
    }
    func stop() {
        player?.stop()
        player = nil
        current = .none
    }
}

struct SoundtrackPicker: View {
    @Environment(\.dismiss) private var dismiss
    @Binding var song: Music
    @State private var initial: Music = .none
    @State private var confirmed = false

    var body: some View {
        NavigationStack {
            List(Music.allCases) { track in
                Button {
                    song = track
                } label: {
                    HStack(spacing: 14) {
                        Image(systemName: track == .none ? "speaker.slash" : "music.note")
                            .font(.title3.bold()).foregroundStyle(.white)
                            .frame(width: 48, height: 48).background(track.color.gradient, in: .rect(cornerRadius: 9))
                        VStack(alignment: .leading) {
                            Text(track.label).font(.headline)
                            Text(track.detail).font(.subheadline).foregroundStyle(.secondary)
                        }
                        Spacer()
                        if song == track {
                            Image(systemName: "checkmark.circle.fill").foregroundStyle(Color.accentColor)
                        }
                    }.contentShape(Rectangle())
                }
                .buttonStyle(.plain).accessibilityIdentifier("music.\(track.rawValue)")
                .accessibilityAddTraits(song == track ? .isSelected : [])
            }
            .navigationTitle("Music").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(role: .cancel) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(role: .confirm) { confirmed = true; dismiss() }.accessibilityIdentifier("music.save")
                }
            }
        }
        .onAppear { initial = song }
        .onDisappear { if !confirmed { song = initial } }
        .presentationDetents([.medium, .large])
    }
}

struct SlideOrder: View {
    @Environment(Library.self) private var library
    @Environment(\.dismiss) private var dismiss
    @State private var draft: [Photo]
    @State private var ids = Set<String>()
    @State private var selected = Set<String>()
    @State private var picker = false
    @State private var choosing = false
    @State private var order = false
    let save: ([Photo]) -> Void

    init(photos: [Photo], save: @escaping ([Photo]) -> Void) {
        _draft = State(initialValue: photos)
        self.save = save
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                if draft.isEmpty {
                    ContentUnavailableView("No Photos", systemImage: "photo.on.rectangle",
                                           description: Text("Add at least one photo or video to continue."))
                } else {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 3), count: 3), spacing: 3) {
                        ForEach(Array(draft.enumerated()), id: \.element.id) { index, photo in
                            slide(photo, number: index + 1)
                        }
                    }
                }
            }
            .background(Color.black)
            .navigationTitle(choosing ? "\(selected.count) Selected" : "")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel", systemImage: "chevron.left") { dismiss() }
                        .accessibilityIdentifier("slides.cancel")
                }
                if !choosing {
                    ToolbarItemGroup(placement: .topBarTrailing) {
                        Button("Add Photos", systemImage: "plus") {
                            ids = Set(draft.map(\.id))
                            picker = true
                        }.accessibilityIdentifier("slides.add")
                        Button("Select") { choosing = true }
                            .disabled(draft.isEmpty).accessibilityIdentifier("slides.select")
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(role: .confirm) {
                        if choosing { choosing = false; selected.removeAll() }
                        else { save(draft); dismiss() }
                    }
                    .disabled(draft.isEmpty && !choosing)
                    .accessibilityIdentifier(choosing ? "slides.end-selection" : "slides.save")
                }
                ToolbarItem(placement: .bottomBar) {
                    if choosing {
                        Button("Remove from Slideshow", systemImage: "minus.circle", role: .destructive) {
                            draft.removeAll { selected.contains($0.id) }
                            selected.removeAll()
                            choosing = false
                        }.disabled(selected.isEmpty).accessibilityIdentifier("slides.remove")
                    } else if draft.count > 1 {
                        Button("Reorder", systemImage: "arrow.up.arrow.down") { order = true }
                            .accessibilityIdentifier("slides.reorder")
                    }
                }
            }
            .sheet(isPresented: $picker, onDismiss: addPhotos) { AlbumSelection(chosen: $ids) }
            .sheet(isPresented: $order) {
                NavigationStack {
                    List {
                        ForEach(Array(draft.enumerated()), id: \.element.id) { index, photo in
                            HStack {
                                Text("\(index + 1)").monospacedDigit().foregroundStyle(.secondary)
                                Thumbnail(item: photo, size: 176).frame(width: 56, height: 56)
                                    .clipShape(.rect(cornerRadius: 8))
                                Text(photo.title).lineLimit(2)
                            }
                        }.onMove { draft.move(fromOffsets: $0, toOffset: $1) }
                    }
                    .environment(\.editMode, .constant(.active))
                    .navigationTitle("Reorder").navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .confirmationAction) {
                            Button(role: .confirm) { order = false }.accessibilityIdentifier("slides.ordered")
                        }
                    }
                }
            }
        }.preferredColorScheme(.dark)
    }

    private func slide(_ photo: Photo, number: Int) -> some View {
        Button {
            choosing = true
            if !selected.insert(photo.id).inserted { selected.remove(photo.id) }
        } label: {
            Color.clear.aspectRatio(0.68, contentMode: .fit)
                .overlay { Thumbnail(item: photo, size: 510) }
                .overlay(alignment: .topLeading) {
                    Text("\(number)").font(.caption.bold()).monospacedDigit().padding(6)
                        .shadow(color: .black, radius: 2)
                }
                .overlay(alignment: .bottomTrailing) {
                    if choosing {
                        Image(systemName: selected.contains(photo.id) ? "checkmark.circle.fill" : "circle")
                            .symbolRenderingMode(.palette).foregroundStyle(.white, .blue)
                            .font(.title2).shadow(radius: 2).padding(7)
                    } else if photo.isVideo {
                        Image(systemName: "video.fill").shadow(radius: 2).padding(7)
                    }
                }
                .clipShape(.rect(cornerRadius: 7))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain).foregroundStyle(.white)
        .accessibilityLabel("Slide \(number), \(photo.title)")
        .accessibilityIdentifier("slides.item.\(photo.id)")
        .accessibilityAddTraits(selected.contains(photo.id) ? .isSelected : [])
        .contextMenu {
            Button("Move to Beginning", systemImage: "arrow.up.to.line") {
                draft.move(fromOffsets: [number - 1], toOffset: 0)
            }.disabled(number == 1)
            Button("Move to End", systemImage: "arrow.down.to.line") {
                draft.move(fromOffsets: [number - 1], toOffset: draft.count)
            }.disabled(number == draft.count)
            Button("Remove from Slideshow", systemImage: "minus.circle", role: .destructive) {
                draft.removeAll { $0.id == photo.id }
                selected.remove(photo.id)
            }
        }
    }

    private func addPhotos() {
        draft.removeAll { !ids.contains($0.id) && !$0.hidden }
        let previous = Set(draft.map(\.id))
        draft += library.visible.filter { ids.contains($0.id) && !previous.contains($0.id) }
    }
}
