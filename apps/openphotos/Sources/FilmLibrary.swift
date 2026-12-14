import Foundation

extension Library {
    /// The saved item is a private copy. It has no dependency on the export
    /// session or the temporary URL owned by the system share activity.
    func saveMovie(_ film: MemoryFilm, title: String, from sources: [Photo]) async throws {
        let name = title.replacingOccurrences(of: "/", with: "-").replacingOccurrences(of: ":", with: "-")
        let file = PickedFile(url: film.url, name: name + ".mp4", movie: true)
        var movie = try await MediaImport.read(file, in: root)
        do {
            try Task.checkCancellation()
            // A source may move into Hidden or Recently Deleted while exporting.
            let current = sources.compactMap { photo($0.id) }
            guard current.count == sources.count, current.allSatisfy({ $0.deletedAt == nil }) else {
                throw MediaError.unavailable
            }
            movie.hidden = current.contains(where: \.hidden) || sources.contains(where: \.hidden)
            movie.caption = title
            movie.accessibilityText = "Slideshow, " + title
            movie.keywords = "slideshow memory"
            guard change({ $0.photos.append(movie) }) else { throw MediaError.cannotSave }
        } catch {
            removeUnused(movie.file)
            throw error
        }
    }
}
