import SwiftUI
import UniformTypeIdentifiers

/// These are independent copies. Deleting a thread does not remove an
/// intentionally exported file. The collection is scoped to the workspace.
struct WorkspaceExports: View {
    @EnvironmentObject private var desk: ChatDesk
    @State private var files: [ArtifactCopy] = []
    @State private var error: String?
    @State private var deleting: ArtifactCopy?
    var body: some View {
        List {
            if let error {
                Text(error).foregroundStyle(.secondary)
                Button("Try again") { reload() }
            } else if files.isEmpty {
                ContentUnavailableView("No saved files", systemImage: "folder",
                                       description: Text("Open an artifact and tap the tray icon to save a local copy."))
                    .accessibilityIdentifier("exports.empty")
            } else {
                Section {
                    ForEach(files) { file in
                        NavigationLink {
                            SavedArtifact(copy: file)
                        } label: {
                            HStack(spacing: 14) {
                                Image(systemName: "doc.text").font(.title2).foregroundStyle(Clay.coral)
                                VStack(alignment: .leading, spacing: 5) {
                                    Text(file.name).lineLimit(2)
                                    Text("\(file.modified.formatted(date: .abbreviated, time: .shortened))  ·  \(ByteCountFormatter.string(fromByteCount: Int64(file.bytes), countStyle: .file))")
                                        .font(.footnote).foregroundStyle(.secondary)
                                }
                            }.padding(.vertical, 5)
                        }.accessibilityIdentifier("export." + file.name)
                            .swipeActions {
                                Button("Delete", systemImage: "trash", role: .destructive) { deleting = file }
                            }
                    }
                } footer: {
                    Text("These copies stay on this device until you delete them here. Changes to a chat or its artifacts don’t change a saved copy.")
                }
            }
        }
        .navigationTitle("Local exports").navigationBarTitleDisplayMode(.inline)
        .onAppear { reload() }
        .confirmationDialog("Delete this local copy?", isPresented: Binding(
            get: { deleting != nil }, set: { if !$0 { deleting = nil } }
        ), titleVisibility: .visible, presenting: deleting) { file in
            Button("Delete file", role: .destructive) {
                do { try desk.workspaceDisk().deleteCopy(file.name); reload() }
                catch { self.error = error.localizedDescription }
            }
        } message: { file in Text(file.name) }
    }

    private func reload() {
        do { files = try desk.workspaceDisk().listCopies(); error = nil }
        catch { self.error = error.localizedDescription }
    }
}

private struct SavedArtifact: View {
    @EnvironmentObject private var desk: ChatDesk
    let copy: ArtifactCopy
    @State private var bodyText: String?
    @State private var status: String?
    @State private var exporting = false
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let status { Text(status).font(.footnote).foregroundStyle(.secondary) }
            if let bodyText {
                ScrollView {
                    Text(verbatim: bodyText).font(.system(size: 16, design: .monospaced))
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .textSelection(.enabled).accessibilityIdentifier("export.content")
                }
                Divider()
                HStack {
                    Button("Copy", systemImage: "doc.on.doc") {
                        UIPasteboard.general.string = bodyText
                        status = "Copied"
                    }
                    Spacer()
                    Button("Save to Files", systemImage: "square.and.arrow.up") { exporting = true }
                }.padding(.vertical, 8)
            }
        }
        .padding(20).navigationTitle(copy.name).navigationBarTitleDisplayMode(.inline)
        .onAppear {
            do { bodyText = try desk.workspaceDisk().readCopy(copy.name) }
            catch { status = error.localizedDescription }
        }
        .fileExporter(isPresented: $exporting, document: MarkdownDocument(bodyText ?? ""),
                      contentType: .plainText, defaultFilename: copy.name) { result in
            switch result {
            case .success: status = "Export complete"
            case .failure(let error): status = error.localizedDescription
            }
        }
    }
}
