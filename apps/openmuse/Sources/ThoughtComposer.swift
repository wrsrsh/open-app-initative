import SwiftUI
import PhotosUI
import ImageIO
import UniformTypeIdentifiers

struct ThoughtComposer: View {
    @Bindable var library: MuseLibrary
    @FocusState private var editing: Bool
    @State private var pickingPhoto = false

    private var destination: String {
        guard let id = library.thought.board else { return "Inbox" }
        return library.workspace.cards[id]?.title ?? "Choose a board"
    }

    var body: some View {
        VStack(spacing: 7) {
            HStack(alignment: .top, spacing: 10) {
                if let photo = library.thought.image, let bytes = photo.bytes,
                   let preview = PhotoAttachment.preview(bytes, size: 190) {
                    Button { library.thought.image = nil } label: {
                        Image(uiImage: preview).resizable().scaledToFill()
                            .frame(width: 55, height: 55).clipShape(.rect(cornerRadius: 7))
                            .overlay(alignment: .topTrailing) {
                                Image(systemName: "xmark.circle.fill").symbolRenderingMode(.palette)
                                    .foregroundStyle(.white, .black.opacity(0.72)).padding(2)
                            }
                    }
                    .accessibilityIdentifier("thought-remove-image").accessibilityLabel("Remove image")
                }
                TextField("A thought to keep", text: $library.thought.text, axis: .vertical)
                    .lineLimit(2...5).font(.body).focused($editing)
                    .accessibilityIdentifier("outbox-draft")
                Button {
                    library.thought = QuickDraft()
                    library.composing = false
                } label: {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary).font(.title3)
                        .frame(width: 28, height: 32, alignment: .top)
                }
                .accessibilityLabel("Close composer").accessibilityIdentifier("thought-close")
            }
            HStack(spacing: 15) {
                Button {
                    editing = false
                    pickingPhoto = true
                } label: {
                    Image(systemName: library.thought.image == nil ? "photo.badge.plus" : "photo")
                        .font(.title3).frame(width: 35, height: 39).contentShape(Rectangle())
                }
                .accessibilityLabel(library.thought.image == nil ? "Attach image" : "Replace image")
                .accessibilityIdentifier("thought-photo")
                Spacer(minLength: 0)
                Menu {
                    Button {
                        library.thought.board = nil
                    } label: { Label("Inbox", systemImage: library.thought.board == nil ? "checkmark" : "tray") }
                    Section("Send to board") {
                        ForEach(library.workspace.search("").filter { $0.kind == .board }) { card in
                            Button {
                                library.thought.board = card.id
                            } label: {
                                Label(card.title, systemImage: library.thought.board == card.id ? "checkmark" : "rectangle.3.group")
                            }
                        }
                    }
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: library.thought.board == nil ? "tray" : "rectangle.3.group")
                        Text(destination).lineLimit(1).truncationMode(.middle)
                        Image(systemName: "chevron.down").font(.caption2)
                    }
                    .font(.subheadline).frame(minHeight: 39)
                }
                .accessibilityIdentifier("thought-destination")
                .accessibilityLabel("Destination").accessibilityValue(destination)
            }
            Button { library.sendThought() } label: {
                Text("Send to OpenMuse").bold().frame(maxWidth: .infinity).frame(height: 50)
                    .overlay(RoundedRectangle(cornerRadius: 4)
                        .stroke(Color.museAccent(library.workspace.dark), lineWidth: 1.8))
            }
            .disabled(!library.thought.hasContent)
            .accessibilityIdentifier("outbox-send")
        }
        .padding(.horizontal, 18).padding(.vertical, 13)
        .background((library.workspace.dark ? Color(white: 0.16) : .white).ignoresSafeArea(edges: .bottom))
        .onAppear { editing = true }
        .sheet(isPresented: $pickingPhoto) {
            PhotoAttachment { library.thought.image = $0 }
                .tint(.museAccent(library.workspace.dark))
        }
    }
}

private struct PhotoAttachment: View {
    let attached: (MuseDelivery) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var browsing = false
    @State private var photo: PhotosPickerItem?
    @State private var loading = false
    @State private var failure: String?

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Button { browsing = true } label: {
                        Label("Choose from Photos", systemImage: "photo.on.rectangle")
                            .frame(minHeight: 42)
                    }
                    .accessibilityIdentifier("thought-photos")
                } footer: {
                    Text("Attach a private copy up to 64 MB. The original stays in Photos.")
                }
                Section("Field notebook") {
                    Button { attachExample() } label: {
                        HStack(spacing: 12) {
                            FinchPlate().frame(width: 82, height: 64)
                                .clipShape(.rect(cornerRadius: 6))
                            VStack(alignment: .leading, spacing: 4) {
                                Text("Coastal finches").foregroundStyle(.primary)
                                Text("Example illustration").font(.footnote).foregroundStyle(.secondary)
                            }
                            Spacer()
                            Image(systemName: "plus.circle")
                        }
                        .padding(.vertical, 4).contentShape(Rectangle())
                    }
                    .accessibilityLabel("Attach finch illustration").accessibilityIdentifier("thought-example")
                }
                if loading { ProgressView("Opening image") }
                if let failure {
                    Text(failure).font(.footnote).foregroundStyle(.secondary)
                        .accessibilityIdentifier("thought-image-error")
                }
            }
            .disabled(loading)
            .navigationTitle("Attach image").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }.accessibilityIdentifier("thought-image-cancel")
                }
            }
            .photosPicker(isPresented: $browsing, selection: $photo, matching: .images)
            .task(id: photo) {
                guard let item = photo else { return }
                loading = true
                failure = nil
                defer { loading = false }
                do {
                    guard let bytes = try await item.loadTransferable(type: Data.self) else {
                        throw CocoaError(.fileReadCorruptFile)
                    }
                    guard !Task.isCancelled else { return }
                    try attach(bytes, name: "Photo")
                } catch {
                    if !Task.isCancelled {
                        failure = "That image couldn’t be attached. " + error.localizedDescription
                        photo = nil
                    }
                }
            }
        }
        .presentationDetents([.medium, .large]).presentationDragIndicator(.visible)
    }

    private func attachExample() {
        let content = FinchPlate().frame(width: 460, height: 354).background(.white)
            .environment(\.colorScheme, .light)
        let renderer = ImageRenderer(content: content)
        renderer.scale = 2
        do {
            guard let data = renderer.uiImage?.pngData() else { throw CocoaError(.fileWriteUnknown) }
            try attach(data, name: "Coastal finches")
        } catch { failure = "The illustration couldn’t be attached. " + error.localizedDescription }
    }

    private func attach(_ data: Data, name: String) throws {
        guard data.count <= 64_000_000 else { throw CocoaError(.fileReadTooLarge) }
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let type = CGImageSourceGetType(source), Self.preview(data, size: 190) != nil else {
            throw CocoaError(.fileReadCorruptFile)
        }
        attached(MuseDelivery(kind: .image, name: name, type: type as String, bytes: data))
        dismiss()
    }

    /// Decode only the small preview while editing the caption. The archive
    /// receives the original bytes, including the image's orientation.
    static func preview(_ bytes: Data, size: Int) -> UIImage? {
        guard let source = CGImageSourceCreateWithData(bytes as CFData, nil) else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: size
        ]
        guard let tile = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return nil }
        return UIImage(cgImage: tile)
    }
}
