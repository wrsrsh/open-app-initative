import SwiftUI
import UniformTypeIdentifiers

struct GraphImportSheet: View {
    @EnvironmentObject private var store: GraphStore
    @Environment(\.dismiss) private var dismiss
    @State private var pickingFile = false
    @State private var typing = false
    @State private var json = ""
    @State private var source = ""
    @State private var failure: String?
    @State private var review: GraphImportReview?
    @FocusState private var editing: Bool

    var body: some View {
        NavigationStack {
            Form {
                if let failure {
                    Section {
                        Label(failure, systemImage: "exclamationmark.triangle.fill")
                            .foregroundStyle(.orange)
                            .accessibilityIdentifier("graphImport.error")
                        Text("No graphs were changed.").font(.footnote).foregroundStyle(.secondary)
                    }
                }
                if let review { summary(review) }
                else if typing { manualInput }
                else { sources }
            }
            .navigationTitle(review == nil ? "Import Graph" : "Review Graph")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }.accessibilityIdentifier("graphImport.cancel")
                }
                ToolbarItem(placement: .confirmationAction) {
                    if let review {
                        Button("Import") {
                            do { try store.restoreGraph(review) }
                            catch { failure = error.localizedDescription }
                        }.accessibilityIdentifier("graphImport.confirm")
                    } else if typing {
                        Button("Review") {
                            editing = false
                            inspect("Pasted JSON") { try store.library.reviewCopy(Data(json.utf8)) }
                        }
                        .disabled(json.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                        .accessibilityIdentifier("graphImport.review")
                    }
                }
            }
        }
        .fileImporter(isPresented: $pickingFile, allowedContentTypes: [.json]) { response in
            switch response {
            case .success(let url):
                inspect(url.lastPathComponent) {
                    let scoped = url.startAccessingSecurityScopedResource()
                    defer { if scoped { url.stopAccessingSecurityScopedResource() } }
                    return try store.library.reviewCopy(Data(contentsOf: url))
                }
            case .failure(let error):
                failure = error.localizedDescription
            }
        }
    }

    private var sources: some View {
        Group {
            Section {
                Button("Choose a JSON File", systemImage: "folder") { pickingFile = true }
                    .accessibilityIdentifier("graphImport.file")
                Button("Paste or Type JSON", systemImage: "text.alignleft") {
                    failure = nil
                    typing = true
                }.accessibilityIdentifier("graphImport.text")
            } header: {
                Text("OpenRoam exports")
            } footer: {
                Text("Review the pages and blocks before importing. Your existing graphs stay separate.")
            }
            Section("On this iPhone") {
                Button("Review Current Graph", systemImage: "doc.on.doc") {
                    inspect(store.graph.name + ".json") {
                        let data = try GraphTransfer.data(for: store.graph)
                        return try store.library.reviewCopy(data)
                    }
                }.accessibilityIdentifier("graphImport.current")
                if store.hasBackup {
                    Button("Open Last Backup", systemImage: "archivebox") {
                        inspect("Latest Graph.json") { try store.backupReview() }
                    }.accessibilityIdentifier("graphImport.backup")
                }
            }
        }
    }

    private var manualInput: some View {
        Group {
            Section("Graph JSON") {
                TextEditor(text: $json).font(.system(.footnote, design: .monospaced))
                    .autocorrectionDisabled().textInputAutocapitalization(.never)
                    .focused($editing).frame(minHeight: 160)
                    .accessibilityLabel("JSON contents").accessibilityIdentifier("graphImport.contents")
                    .onChange(of: json) { failure = nil }
            }
            changeSource
        }
    }

    private var changeSource: some View {
        Button("Choose Another Source", systemImage: "arrow.uturn.left") {
            editing = false
            review = nil
            failure = nil
            typing = false
        }.accessibilityIdentifier("graphImport.change")
    }

    @ViewBuilder
    private func summary(_ review: GraphImportReview) -> some View {
        Section {
            LabeledContent("Source", value: source)
            LabeledContent("New graph", value: review.title)
                .accessibilityIdentifier("graphImport.target")
        } footer: {
            Text("Import creates an independent copy. Links, block order and dates are preserved.")
        }
        Section("Contents") {
            LabeledContent("Pages", value: "\(review.pageCount)")
            LabeledContent("Blocks", value: "\(review.noteCount)")
            LabeledContent("Daily notes", value: "\(review.dayCount)")
            LabeledContent("References", value: "\(review.referenceCount)")
            if review.draftCount > 0 { LabeledContent("Drafts", value: "\(review.draftCount)") }
            if review.trashedCount > 0 { LabeledContent("In Trash", value: "\(review.trashedCount)") }
        }
        Section("Pages") {
            ForEach(review.graph.available) { page in
                DisclosureGroup {
                    if let date = page.daily {
                        Text(date.formatted(date: .complete, time: .omitted))
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    if page.blocks.isEmpty { Text("Empty page").foregroundStyle(.secondary) }
                    ForEach(page.blocks) { block in
                        HStack(alignment: .firstTextBaseline, spacing: 7) {
                            Image(systemName: block.task?.icon ?? "circle.fill")
                                .font(.system(size: block.task == nil ? 5 : 12))
                                .foregroundStyle(RoamPalette.icon)
                                .accessibilityHidden(true)
                            Text(block.body).lineLimit(4)
                        }
                        .padding(.leading, CGFloat(min(block.level, 6) * 12))
                        .font(.subheadline)
                    }
                } label: {
                    HStack {
                        Image(systemName: page.daily == nil ? "doc.text" : "calendar")
                            .foregroundStyle(RoamPalette.icon)
                        Text(page.title)
                        Spacer()
                        Text("\(page.blocks.count)").foregroundStyle(.secondary)
                    }
                }
                .accessibilityIdentifier("graphImport.page." + page.title)
            }
        }
        changeSource
    }

    private func inspect(_ name: String, load: () throws -> GraphImportReview) {
        failure = nil
        do {
            review = try load()
            source = name
        } catch {
            review = nil
            failure = error.localizedDescription
        }
    }
}
