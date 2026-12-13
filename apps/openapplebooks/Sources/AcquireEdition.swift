import SwiftUI

struct AcquireEdition: View {
    @Environment(Bookshelf.self) private var shelf
    @Environment(\.dismiss) private var dismiss
    let book: Book
    let restoring: Bool
    @State private var building = false
    @State private var finished = false
    @State private var errorMessage: String?
    @State private var progress = Progress(totalUnitCount: -1)

    var body: some View {
        NavigationStack {
            VStack(spacing: 20) {
                HStack(alignment: .center, spacing: 14) {
                    Cover(book: book, width: 55)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(book.title).font(.headline)
                        Text(book.author).font(.subheadline)
                        Text(book.publisher).font(.caption).foregroundStyle(.secondary)
                    }.frame(maxWidth: .infinity, alignment: .leading)
                }
                Divider()
                if finished {
                    Label("Ready to Read", systemImage: "checkmark.circle.fill")
                        .font(.headline).foregroundStyle(.blue).accessibilityIdentifier("acquire.ready")
                    Button("Done") { dismiss() }.buttonStyle(.borderedProminent)
                        .accessibilityIdentifier("acquire.done")
                } else if building {
                    ProgressView(progress).progressViewStyle(.linear)
                        .accessibilityLabel("Preparing chapters").accessibilityIdentifier("acquire.preparing")
                    Button("Stop", systemImage: "stop.fill") { building = false }
                        .accessibilityIdentifier("acquire.stop")
                } else {
                    Text(errorMessage ?? (restoring
                         ? "Rebuild the local reading copy with your saved notes and place in the book."
                         : "This free edition opens offline. Your place in the sample carries over to the full book."))
                        .font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                    Button {
                        errorMessage = nil
                        progress = Progress(totalUnitCount: -1)
                        building = true
                    } label: {
                        Text(errorMessage != nil ? "Try Again" : restoring ? "Restore" : "Get")
                            .font(.headline).frame(minWidth: 138, minHeight: 34)
                    }
                    .buttonStyle(.borderedProminent).buttonBorderShape(.capsule)
                    .accessibilityIdentifier("acquire.confirm")
                }
            }
            .padding(.horizontal, 28).padding(.vertical, 16)
            .navigationTitle(restoring ? "Restore Reading Copy" : "Add to Library")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if !finished && !building {
                    ToolbarItem(placement: .cancellationAction) {
                        Button(role: .cancel) { dismiss() }.accessibilityIdentifier("acquire.cancel")
                    }
                }
            }
        }
        .presentationDetents([.height(355), .large])
        .interactiveDismissDisabled(building)
        .task(id: building) { if building { await prepare() } }
    }

    @MainActor private func prepare() async {
        guard let url = book.url, let copy = shelf.readingCopy(book) else {
            errorMessage = BookError.missing.localizedDescription
            building = false
            return
        }
        let tracker = progress
        let worker = Task.detached(priority: .userInitiated) {
            let text = try Publication.read(url, progress: tracker)
            try Task.checkCancellation()
            try copy.store(text)
        }
        do {
            try await withTaskCancellationHandler { try await worker.value } onCancel: { worker.cancel() }
            try Task.checkCancellation()
            guard building, tracker === progress else { return }
            if !restoring { shelf.acquire(book) }
            shelf.data.reads[book.id, default: ReadingState()].copyRemoved = nil
            finished = true
        } catch {
            guard !Task.isCancelled, tracker === progress else { return }
            errorMessage = error.localizedDescription
        }
        building = false
    }
}
