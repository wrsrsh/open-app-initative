import SwiftUI

struct AcquireEdition: View {
    @Environment(\.dismiss) private var dismiss
    let book: Book
    let restoring: Bool
    let confirm: () -> Void
    @State private var approved = false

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
                if approved {
                    Label("Request Confirmed", systemImage: "checkmark.circle.fill")
                        .font(.headline).foregroundStyle(.blue).accessibilityIdentifier("acquire.ready")
                    Button("Done") { dismiss() }.buttonStyle(.borderedProminent)
                        .accessibilityIdentifier("acquire.done")
                } else {
                    Text(restoring
                         ? "Rebuild the local reading copy with your saved notes and place in the book."
                         : "This free edition opens offline. Your place in the sample carries over to the full book.")
                        .font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                    Button {
                        confirm()
                        approved = true
                    } label: {
                        Text(restoring ? "Restore" : "Get")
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
                if !approved {
                    ToolbarItem(placement: .cancellationAction) {
                        Button(role: .cancel) { dismiss() }.accessibilityIdentifier("acquire.cancel")
                    }
                }
            }
        }
        .presentationDetents([.height(355), .large])
    }
}

@Observable @MainActor final class EditionBuilder {
    private(set) var request: UUID?
    private(set) var tracker = Progress(totalUnitCount: 100)
    private(set) var building = false
    private var authorized = false

    func confirm() { authorized = true }

    func beginIfConfirmed() {
        guard authorized else { return }
        authorized = false
        tracker = Progress(totalUnitCount: 100)
        building = false
        request = UUID()
    }

    func stop() {
        request = nil
        tracker.cancel()
        building = false
    }

    func prepare(_ book: Book, in shelf: Bookshelf) async {
        guard let token = request else { return }
        defer {
            if token == request {
                request = nil
                building = false
            }
        }
        guard let url = book.url, let copy = shelf.readingCopy(book) else {
            shelf.alert = BookError.missing.localizedDescription
            return
        }
        let progress = tracker
        let slow = Bookshelf.isStudying && ProcessInfo.processInfo.arguments.contains("-SlowBookNetwork")
        do {
            if slow { try await Task.sleep(for: .seconds(2)) }
            try Task.checkCancellation()
            guard request == token else { return }
            guard FileManager.default.isReadableFile(atPath: url.path) else { throw BookError.missing }
            progress.completedUnitCount = 5
            let chapters = Progress(totalUnitCount: -1)
            progress.addChild(chapters, withPendingUnitCount: 80)
            building = true
            let worker = Task.detached(priority: .userInitiated) {
                let text = try Publication.read(url, progress: chapters)
                try Task.checkCancellation()
                if slow { try await Task.sleep(for: .seconds(2)) }
                try Task.checkCancellation()
                guard !progress.isCancelled else { throw CancellationError() }
                try copy.store(text)
            }
            try await withTaskCancellationHandler { try await worker.value } onCancel: { worker.cancel() }
            try Task.checkCancellation()
            guard request == token else { return }
            progress.completedUnitCount = 100
            if !shelf.owns(book) { shelf.acquire(book) }
            shelf.data.reads[book.id, default: ReadingState()].copyRemoved = nil
        } catch is CancellationError {
            return
        } catch {
            if request == token, !Task.isCancelled { shelf.alert = error.localizedDescription }
        }
    }
}

struct ReadingCopyProgress: View {
    let tracker: Progress
    let stop: () -> Void

    var body: some View {
        Button(action: stop) {
            TimelineView(.periodic(from: .now, by: 0.12)) { _ in
                let progress = min(1, max(0, tracker.fractionCompleted))
                ZStack {
                    Circle().stroke(.black.opacity(0.14), lineWidth: 2.5)
                    Circle().trim(from: 0, to: progress)
                        .stroke(.black, style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                    RoundedRectangle(cornerRadius: 1.5).fill(.black).frame(width: 10, height: 10)
                }.frame(width: 25, height: 25)
            }
            .frame(maxWidth: .infinity, minHeight: 50).contentShape(Capsule())
        }
        .background(.white, in: Capsule())
        .accessibilityLabel("Stop preparing reading copy")
        .accessibilityIdentifier("acquire.stop")
    }
}
