import SwiftUI
import Vision

enum CategoryAnalysis {
    static func suggestions(source: URL, edit: Adjustment) async throws -> Set<PhotoCategory> {
        guard let image = await PhotoRenderer.load(source, movie: false, edit: edit, size: 1200)?.cgImage else {
            throw MediaError.unreadable
        }
        try Task.checkCancellation()
        return try await Task.detached(priority: .userInitiated) {
            var result = Set<PhotoCategory>()
            var succeeded = false
            let handler = VNImageRequestHandler(cgImage: image)
            let people = VNDetectHumanRectanglesRequest()
            people.upperBodyOnly = true
            // A particular model may be unavailable on a device. Do not discard successful requests.
            if (try? handler.perform([people])) != nil {
                succeeded = true
                if people.results?.contains(where: { $0.confidence >= 0.6 }) == true { result.insert(.person) }
            }
            let animals = VNRecognizeAnimalsRequest()
            if (try? handler.perform([animals])) != nil {
                succeeded = true
                for animal in animals.results ?? [] {
                    if let top = animal.labels.first, top.confidence >= 0.65,
                       let category = PhotoCategory.classify(top.identifier) { result.insert(category) }
                }
            }
            let scene = VNClassifyImageRequest()
            if (try? handler.perform([scene])) != nil {
                succeeded = true
                for prediction in scene.results ?? [] where prediction.confidence >= 0.65 {
                    if let tag = PhotoCategory.classify(prediction.identifier) { result.insert(tag) }
                }
            }
            guard succeeded else { throw MediaError.unavailable }
            return result
        }.value
    }
}

struct PhotoCategoryEditor: View {
    @Environment(Library.self) private var library
    @Environment(\.dismiss) private var dismiss
    let item: Photo
    @State private var labels: CategoryLabels
    @State private var request: UUID?
    @State private var result: String?
    @State private var error = false

    init(item: Photo) {
        self.item = item
        _labels = State(initialValue: item.categoryLabels ?? CategoryLabels())
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack(spacing: 16) {
                        Thumbnail(item: item, size: 220).frame(width: 74, height: 74)
                            .clipShape(.rect(cornerRadius: 12))
                        VStack(alignment: .leading, spacing: 4) {
                            Text(item.title).font(.headline).lineLimit(2)
                            Text("Only on this device").font(.subheadline).foregroundStyle(.secondary)
                        }
                    }
                    Button {
                        result = nil
                        request = UUID()
                    } label: {
                        HStack {
                            Label("Suggest Categories", systemImage: "sparkle.magnifyingglass")
                            Spacer()
                            if request != nil { ProgressView() }
                        }
                    }
                    .disabled(request != nil)
                    .accessibilityIdentifier("categories.analyze")
                    if let result {
                        Text(result).font(.footnote).foregroundStyle(.secondary)
                            .accessibilityIdentifier("categories.result")
                    }
                } footer: {
                    Text("Look for people, cats, dogs and common scenes in this photo. Suggestions may be inaccurate. No names or face profiles are created.")
                }

                Section {
                    ForEach(PhotoCategory.allCases, id: \.self) { category in
                        let active = labels.categories(for: item.originalTags).contains(category)
                        Button {
                            labels.choose(category, enabled: !active)
                        } label: {
                            HStack {
                                Text(category.title).foregroundStyle(.primary)
                                Spacer()
                                if labels.suggestions.contains(category) && !labels.removed.contains(category) {
                                    Text("Suggested").font(.caption).foregroundStyle(.secondary)
                                }
                                Image(systemName: active ? "checkmark.circle.fill" : "circle")
                                    .foregroundStyle(active ? Color.accentColor : Color.secondary)
                                    .accessibilityHidden(true)
                            }.contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("categories." + category.rawValue)
                        .accessibilityAddTraits(active ? .isSelected : [])
                    }
                } header: { Text("Categories") }
                  footer: { Text("Changes update your collections and search. Your original photo, captions and keywords stay intact.") }

                Button("Reset Categories", role: .destructive) {
                    labels = CategoryLabels()
                    result = nil
                }
                .disabled(request != nil)
                .accessibilityIdentifier("categories.reset")
            }
            .navigationTitle("Photo Categories")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(role: .cancel) { dismiss() }.accessibilityIdentifier("categories.cancel")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(role: .confirm) {
                        guard let current = library.photo(item.id), current.visible, !current.isVideo,
                              library.update([item.id], { $0.categoryLabels = labels == CategoryLabels() ? nil : labels })
                        else { error = true; return }
                        dismiss()
                    }
                    .disabled(request != nil)
                    .accessibilityIdentifier("categories.save")
                }
            }
            .alert("Couldn’t Save Categories", isPresented: $error) { Button("OK", role: .cancel) {} }
            .task(id: request) {
                guard let ticket = request else { return }
                do {
                    let guesses = try await CategoryAnalysis.suggestions(source: library.mediaURL(item), edit: item.edit)
                    guard !Task.isCancelled, ticket == request else { return }
                    labels.suggestions = guesses
                    result = guesses.isEmpty ? "No confident suggestions. You can choose below." : "Review the suggested categories below."
                } catch {
                    guard !Task.isCancelled, ticket == request else { return }
                    result = "Analysis is unavailable. You can still choose categories."
                }
                request = nil
            }
        }
    }
}
