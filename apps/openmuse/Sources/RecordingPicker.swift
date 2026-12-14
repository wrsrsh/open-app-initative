import SwiftUI
import AVFoundation
import UniformTypeIdentifiers

/// Importing an existing clip never needs the microphone. Opening a file
/// prepares a local copy for review, without starting speech recognition.
struct RecordingPicker: View {
    let library: MuseLibrary
    let choose: (RecordingFile) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var browsing = false
    @State private var failure: String?
    @State private var importing = false

    private var items: [MuseCard] {
        library.workspace.cards.values.filter { $0.kind == .audio && $0.asset != nil }
            .sorted { ($0.capturedAt ?? .distantPast) > ($1.capturedAt ?? .distantPast) }
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Button { browsing = true } label: {
                        Label("Browse Files", systemImage: "folder").frame(minHeight: 40)
                    }
                    .accessibilityIdentifier("recording-browse")
                } footer: {
                    Text("Choose an audio file up to 64 MB. You can listen before starting offline transcription.")
                }
                if let failure {
                    Label(failure, systemImage: "exclamationmark.circle")
                        .font(.callout).foregroundStyle(.secondary)
                        .accessibilityIdentifier("recording-file-error")
                }
                if !items.isEmpty {
                    Section("Recordings in this workspace") {
                        ForEach(items) { card in
                            Button { pick(card) } label: {
                                HStack(spacing: 12) {
                                    Image(systemName: "waveform").font(.title2)
                                        .frame(width: 44, height: 50)
                                        .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: 8))
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(card.title).font(.body.weight(.medium)).foregroundStyle(.primary)
                                        if !card.text.isEmpty {
                                            Text(card.text).font(.footnote).lineLimit(2).foregroundStyle(.secondary)
                                        }
                                        if let date = card.capturedAt {
                                            Text(verbatim: date.formatted(date: .abbreviated, time: .shortened))
                                                .font(.caption).foregroundStyle(.tertiary)
                                        }
                                    }
                                    Spacer()
                                    Image(systemName: "chevron.forward").font(.footnote)
                                }.padding(.vertical, 5).contentShape(Rectangle())
                            }
                            .accessibilityIdentifier("recording-" + card.title)
                        }
                    }
                }
            }
            .disabled(importing)
            .navigationTitle("Open a recording").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }.accessibilityIdentifier("recording-close")
                }
            }
            .fileImporter(isPresented: $browsing, allowedContentTypes: [.audio]) { result in
                do {
                    let url = try result.get()
                    let access = url.startAccessingSecurityScopedResource()
                    defer { if access { url.stopAccessingSecurityScopedResource() } }
                    let info = try url.resourceValues(forKeys: [.contentTypeKey])
                    let format = info.contentType ?? UTType(filenameExtension: url.pathExtension)
                    try load(url, name: url.lastPathComponent, type: format)
                } catch let error as CocoaError where error.code == .userCancelled {
                    return
                } catch { failure = "Couldn’t open that recording. " + error.localizedDescription }
            }
        }
        .presentationDetents([.medium, .large]).presentationDragIndicator(.visible)
    }

    private func pick(_ card: MuseCard) {
        guard let asset = card.asset else { return }
        let fallback = URL(fileURLWithPath: card.title).pathExtension
        let format = card.type.flatMap { UTType($0) } ?? UTType(filenameExtension: fallback)
        do {
            try load(library.archive.file(for: asset), name: card.title, type: format, original: card)
        } catch { failure = "The original recording could not be opened. " + error.localizedDescription }
    }

    private func load(_ file: URL, name: String, type: UTType?, original: MuseCard? = nil) throws {
        guard !importing else { return }
        failure = nil
        importing = true
        defer { importing = false }
        guard let type, type.conforms(to: .audio), let suffix = type.preferredFilenameExtension else {
            throw CocoaError(.fileReadUnsupportedScheme)
        }
        let clip = try RecordingFile.copy(from: file, title: name, annotation: original?.text ?? "",
                                          type: type.identifier, suffix: suffix, fromWorkspace: original != nil)
        guard let audio = try? AVAudioPlayer(contentsOf: clip.url), audio.duration.isFinite, audio.duration > 0 else {
            clip.discard()
            throw CocoaError(.fileReadCorruptFile)
        }
        choose(clip)
        dismiss()
    }
}
