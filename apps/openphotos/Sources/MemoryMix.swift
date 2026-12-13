import SwiftUI
import AVFAudio

struct MemorySettings: Codable, Hashable, Sendable {
    var look: Look = .original
    var music: Music = .none
    var loop = true
    var muted = true
    var duration: Double = 4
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
    @State private var picker = false
    let save: ([Photo]) -> Void

    init(photos: [Photo], save: @escaping ([Photo]) -> Void) {
        _draft = State(initialValue: photos)
        self.save = save
    }
    var body: some View {
        NavigationStack {
            List {
                Button("Add Photos", systemImage: "photo.badge.plus") {
                    ids = Set(draft.map(\.id))
                    picker = true
                }.accessibilityIdentifier("slides.add")
                ForEach(Array(draft.enumerated()), id: \.element.id) { index, photo in
                    HStack {
                        Text("\(index + 1)").font(.callout.monospacedDigit()).foregroundStyle(.secondary)
                        Thumbnail(item: photo, size: 176).frame(width: 56, height: 56)
                            .clipShape(.rect(cornerRadius: 8))
                        VStack(alignment: .leading, spacing: 3) {
                            Text(photo.title).lineLimit(1)
                            Text(photo.dateLabel).font(.caption).foregroundStyle(.secondary)
                        }
                    }.accessibilityElement(children: .combine)
                }
                .onDelete { draft.remove(atOffsets: $0) }
                .onMove { draft.move(fromOffsets: $0, toOffset: $1) }
            }
            .environment(\.editMode, .constant(.active))
            .navigationTitle("Manage Photos").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(role: .cancel) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(role: .confirm) { save(draft); dismiss() }
                        .disabled(draft.isEmpty).accessibilityIdentifier("slides.save")
                }
            }
            .sheet(isPresented: $picker, onDismiss: {
                draft.removeAll { !ids.contains($0.id) && !$0.hidden }
                let previous = Set(draft.map(\.id))
                draft += library.visible.filter { ids.contains($0.id) && !previous.contains($0.id) }
            }) { AlbumSelection(chosen: $ids) }
        }
    }
}
