import SwiftUI
import UniformTypeIdentifiers

struct SoundtrackPicker: View {
    @Environment(Library.self) private var library
    @Environment(\.dismiss) private var dismiss
    @Binding var song: Music
    let active: Set<Music>
    let confirm: (Music) -> Void

    @State private var choosing = false
    @State private var reading = false
    @State private var message: String?
    @State private var removing: MemoryTrack?

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(Music.builtIns) { option($0) }
                }
                Section {
                    Button {
                        choosing = true
                    } label: {
                        Label("Add from Files", systemImage: "folder.badge.plus")
                    }.accessibilityIdentifier("music.add-file")
                    #if DEBUG && targetEnvironment(simulator)
                    if let url = library.musicExample {
                        Button("Add Morning Walk Example", systemImage: "waveform.badge.plus") {
                            add(url, scoped: false)
                        }.accessibilityIdentifier("music.add-example")
                    }
                    #endif
                    ForEach(library.musicLibrary) { track in
                        HStack(spacing: 4) {
                            option(.imported(track))
                            management(track)
                        }
                    }
                } header: {
                    Text("My Music")
                } footer: {
                    Text("Adding a song saves a copy on this device. Remove unused copies here. Songs used in a saved memory or an open mix are protected.")
                }
            }
            .disabled(reading)
            .overlay {
                if reading {
                    ProgressView("Adding Music…")
                        .padding(24).background(.regularMaterial, in: .rect(cornerRadius: 22))
                }
            }
            .navigationTitle("Music").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(role: .cancel) { dismiss() }
                        .disabled(reading).accessibilityIdentifier("music.cancel")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(role: .confirm) { confirm(song); dismiss() }
                        .disabled(reading).accessibilityIdentifier("music.save")
                }
            }
            .fileImporter(isPresented: $choosing, allowedContentTypes: [.audio]) { result in
                switch result {
                case .success(let file): add(file, scoped: true)
                case .failure(let error): message = error.localizedDescription
                }
            }
            .alert("Music Unavailable", isPresented: Binding(
                get: { message != nil }, set: { if !$0 { message = nil } }
            )) {
                Button("OK", role: .cancel) {}
            } message: { Text(message ?? "") }
            .alert("Remove Song?", isPresented: Binding(
                get: { removing != nil }, set: { if !$0 { removing = nil } }
            ), presenting: removing) { track in
                Button("Remove", role: .destructive) {
                    do { try library.removeMusic(track) }
                    catch { message = error.localizedDescription }
                }
                Button("Cancel", role: .cancel) {}
            } message: { track in
                Text("Only the copy of “\(track.title)” in My Music will be deleted. The file you added it from will stay in Files.")
            }
        }
        .interactiveDismissDisabled(reading)
        .presentationDetents([.large])
    }

    private func add(_ file: URL, scoped: Bool) {
        guard !reading else { return }
        reading = true
        Task {
            defer { reading = false }
            do { song = try await library.importMusic(file, scoped: scoped) }
            catch { message = error.localizedDescription }
        }
    }

    @ViewBuilder
    private func management(_ track: MemoryTrack) -> some View {
        let uses = library.memoriesUsing(track)
        if uses > 0 || active.contains(.imported(track)) || song == .imported(track) {
            Image(systemName: "lock.fill")
                .foregroundStyle(.secondary)
                .frame(width: 38, height: 44)
                .accessibilityLabel(uses == 0 ? "In this mix" : uses == 1 ? "In one memory" : "In \(uses) memories")
                .accessibilityIdentifier("music.in-use.\(track.title)")
        } else {
            Button {
                removing = track
            } label: {
                Image(systemName: "minus.circle").foregroundStyle(.red)
                    .frame(width: 38, height: 44).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Remove \(track.title)")
            .accessibilityIdentifier("music.remove.\(track.title)")
        }
    }

    private func option(_ track: Music) -> some View {
        Button {
            song = track
        } label: {
            HStack(spacing: 14) {
                Image(systemName: track == .none ? "speaker.slash" : "music.note")
                    .font(.title3.bold()).foregroundStyle(.white)
                    .frame(width: 48, height: 48).background(track.color.gradient, in: .rect(cornerRadius: 9))
                VStack(alignment: .leading) {
                    Text(track.label).font(.headline).lineLimit(2)
                    Text(track.detail).font(.subheadline).foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
                if song == track {
                    Image(systemName: "checkmark.circle.fill").foregroundStyle(Color.accentColor)
                }
            }.contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(track.label)
        .accessibilityValue(track.detail)
        .accessibilityIdentifier("music.\(track.id)")
        .accessibilityAddTraits(song == track ? .isSelected : [])
    }
}
