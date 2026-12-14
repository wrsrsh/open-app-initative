import SwiftUI
import UniformTypeIdentifiers

struct FilesLocation: View {
    @EnvironmentObject private var store: WriterStore
    @Environment(\.scenePhase) private var phase
    @State private var rows: [WriterExchange.Item] = []
    @State private var publications: [WriterExchange.Item] = []
    @State private var selected: WriterExchange.Copy?
    @State private var choosing = false

    var body: some View {
        List {
            Section {
                Button("Choose from Files", systemImage: "folder") { choosing = true }
                    .accessibilityIdentifier("exports.browse")
            } footer: {
                Text("Import a copy into your library. Edits in Writer leave the original file untouched.")
            }
            Section("Exports") {
                if rows.isEmpty {
                    Text("Save a copy from Export to see it here.").foregroundStyle(.secondary)
                }
                ForEach(rows) { item in
                    Button { load(item.url) } label: {
                        HStack(spacing: 13) {
                            Image(systemName: "doc.text").font(.title2).foregroundStyle(Color.accentColor)
                            VStack(alignment: .leading, spacing: 4) {
                                Text(item.name).font(.body.weight(.medium)).lineLimit(1).truncationMode(.middle)
                                HStack {
                                    Text(ByteCountFormatter.string(fromByteCount: Int64(item.size), countStyle: .file))
                                    Text("·")
                                    Text(item.modified, style: .relative)
                                }.font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            Image(systemName: "chevron.right").foregroundStyle(.secondary).font(.footnote)
                        }.contentShape(Rectangle()).padding(.vertical, 5)
                    }.buttonStyle(.plain).accessibilityIdentifier("exports.file." + item.name)
                        .contextMenu {
                            ShareLink(item: item.url) { Label("Share File", systemImage: "square.and.arrow.up") }
                        }
                }
            }
            if !publications.isEmpty {
                Section("PDF Copies") {
                    ForEach(publications) { item in
                        NavigationLink {
                            WriterPrintPreview(url: item.url)
                        } label: {
                            HStack(spacing: 13) {
                                Image(systemName: "doc.richtext").font(.title2).foregroundStyle(Color.accentColor)
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(item.name).font(.body.weight(.medium)).lineLimit(1).truncationMode(.middle)
                                    Text(ByteCountFormatter.string(fromByteCount: Int64(item.size), countStyle: .file))
                                        .font(.caption).foregroundStyle(.secondary)
                                }
                            }.padding(.vertical, 5)
                        }
                        .accessibilityIdentifier("exports.pdf." + item.name)
                        .contextMenu {
                            ShareLink(item: item.url) { Label("Share PDF", systemImage: "square.and.arrow.up") }
                        }
                    }
                }
            }
        }
        .navigationTitle("Files").navigationBarTitleDisplayMode(.inline)
        .refreshable { refresh() }
        .onAppear { refresh() }
        .onChange(of: phase) { _, new in if new == .active { refresh() } }
        .fileImporter(isPresented: $choosing, allowedContentTypes: [.plainText, UTType(filenameExtension: "md") ?? .text]) { result in
            do { load(try result.get()) }
            catch CocoaError.userCancelled {}
            catch { store.error = error.localizedDescription }
        }
        .sheet(item: $selected) { copy in
            let name = store.library.uniqueName(copy.name, in: nil)
            NavigationStack {
                ScrollView {
                    Text(verbatim: copy.text).textSelection(.enabled).font(.system(size: 16, design: .monospaced))
                        .lineSpacing(5).frame(maxWidth: .infinity, alignment: .leading)
                        .padding(19).accessibilityIdentifier("exports.preview")
                }
                .safeAreaInset(edge: .bottom) {
                    VStack(alignment: .leading, spacing: 10) {
                        if name != copy.name {
                            Text("A document with this name exists. The new copy will be called “\(name)”.")
                                .font(.footnote).foregroundStyle(.secondary)
                        }
                        Button {
                            selected = nil
                            store.create(name, text: copy.text)
                        } label: {
                            Text("Import a Copy").font(.body.weight(.medium)).frame(maxWidth: .infinity, minHeight: 35)
                        }.buttonStyle(.borderedProminent).accessibilityIdentifier("exports.import")
                    }.padding(18).background(.bar)
                }
                .navigationTitle(copy.name).navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Cancel") { selected = nil }.accessibilityIdentifier("exports.cancel")
                    }
                }
            }
        }
    }

    private func refresh() {
        do {
            rows = try store.exchange?.items() ?? []
            publications = try store.exchange?.printCopies() ?? []
        }
        catch { store.error = error.localizedDescription }
    }

    private func load(_ url: URL) {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        do { selected = try WriterExchange.read(url) }
        catch { store.error = error.localizedDescription }
    }
}
