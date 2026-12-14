import Foundation
import SwiftUI
import Observation
import UIKit
import ImageIO
import AVFoundation
import PhotosUI
import CoreTransferable
import UniformTypeIdentifiers

extension Bundle {
    func photoResource(_ file: String) -> URL? {
        url(forResource: file, withExtension: nil) ??
            url(forResource: file, withExtension: nil, subdirectory: "Resources")
    }
}

struct Photo: Identifiable, Codable, Hashable, Sendable {
    var id = UUID().uuidString
    var file: String
    var originalName: String
    var captured: Date
    var added: Date
    var type: Kind = .image
    var duration: Double = 0
    var width: Int
    var height: Int
    var sample: Sample?
    #if DEBUG && targetEnvironment(simulator)
    // A still has its own file. Keep test provenance separate from the sample
    // field, which would make mediaURL return the original movie instead.
    var exampleFrameSource: String?
    #endif
    var caption = ""
    var accessibilityText = ""
    var indexedText: String?
    var keywords = ""
    var categoryLabels: CategoryLabels?
    var location = ""
    var coordinate: PlaceCoordinate?
    var cameraFacts: CameraFacts?
    var zoneID: String?
    var originalDate: Date?
    var originalZone: String?
    var rating = 0
    var favorite = false
    var excludedFromFeatured: Bool?
    var wallpaperCopy: Bool?
    var hidden = false
    var deletedAt: Date?
    var viewed: Date?
    var shared: Date?
    var edit = Adjustment()
    var trimmedFile: String?
    var trimmedDuration: Double?
    var trimmedStart: Double?
    var trimmedEnd: Double?

    enum Kind: String, Codable, Sendable { case image, video }

    var isVideo: Bool { type == .video }
    var edited: Bool { edit != Adjustment() || trimmedFile != nil }
    var visible: Bool { !hidden && deletedAt == nil }
    var displayDuration: Double { trimmedDuration ?? duration }
    var title: String {
        if !caption.isEmpty { return caption }
        return sample?.label ?? originalName
    }
    var sourceDescription: String { sample?.place ?? "" }
    var place: String { location.isEmpty ? sourceDescription : location }
    var timeRemaining: Int {
        guard let deletedAt else { return 0 }
        return max(0, Int(ceil(deletedAt.addingTimeInterval(Self.retention).timeIntervalSinceNow / 86_400)))
    }
    static let retention: TimeInterval = 30 * 86_400
    var isScreenshot: Bool { tags.contains("screenshot") }
    var originalTags: Set<String> {
        var values = Set([sample?.tags ?? "", keywords].joined(separator: " ").lowercased()
            .split(whereSeparator: { !$0.isLetter && !$0.isNumber }).map(String.init))
        if originalName.localizedCaseInsensitiveContains("screenshot") { values.insert("screenshot") }
        return values
    }

    var tags: Set<String> { (categoryLabels ?? CategoryLabels()).tags(for: originalTags) }
    var isPetOrPerson: Bool { !tags.isDisjoint(with: ["dog", "pet", "cat", "person", "portrait", "people"]) }

    func matches(_ query: String, albums: [Album]) -> Bool {
        let terms = query.split(whereSeparator: { $0.isWhitespace })
        if terms.isEmpty { return true }
        let facts = [
            caption, accessibilityText, sample?.label ?? "", tags.sorted().joined(separator: " "), location, sourceDescription,
            originalName, indexedText ?? "", isVideo ? "video videos movie" : "photo photos image",
            favorite ? "favorite favorites" : "", edited ? "edited" : "",
            format(.dateTime.weekday(.wide).year().month(.wide).day()),
            format(.dateTime.month(.abbreviated).day().year()),
            albums.filter { $0.items.contains(id) }.map(\.name).joined(separator: " "),
            rating == 0 ? "" : "\(rating) stars", isScreenshot ? "screenshots" : ""
        ]
        let search = facts.joined(separator: " ")
        return terms.allSatisfy { search.localizedStandardContains(String($0)) }
    }

    var dateLabel: String {
        var c = Calendar.current
        c.timeZone = timeZone
        if c.isDateInToday(captured) { return "Today" }
        if c.isDateInYesterday(captured) { return "Yesterday" }
        if c.isDate(captured, equalTo: .now, toGranularity: .year) {
            return format(.dateTime.month(.wide).day())
        }
        return format(.dateTime.month(.abbreviated).day().year())
    }
}

struct Sample: Codable, Hashable, Sendable {
    let file, time, label, tags, place, author, source: String
    var monthCover: Bool?
    var yearCover: Bool?
}

struct Album: Identifiable, Codable, Hashable, Sendable {
    var id = UUID().uuidString
    var name: String
    var items: [Photo.ID]
    var memory = false
    var playback: MemorySettings?
    var sharePlan: AlbumSharePlan?
}

enum Shelf: String, CaseIterable, Codable, Identifiable, Sendable {
    case memories = "Memories", pinned = "Pinned", albums = "Albums", people = "People & Pets"
    case featured = "Featured Photos", shared = "Shared Albums"
    case days = "Recent Days", trips = "Trips", media = "Media Types"
    case utilities = "Utilities", wallpapers = "Wallpaper Suggestions"
    var id: Self { self }
}

enum Folder: String, Codable, CaseIterable, Identifiable, Sendable {
    case favorites = "Favorites", saved = "Recently Saved", map = "Map", videos = "Videos"
    case screenshots = "Screenshots", trash = "Recently Deleted", hidden = "Hidden"
    case viewed = "Recently Viewed", shared = "Recently Shared", imports = "Imports", edited = "Edited"
    case rated = "Star Ratings", people = "People & Pets", duplicate = "Duplicates", noAlbum = "Not in an Album"
    case photos = "Photos", portraits = "Portrait", panorama = "Panoramas", featured = "Featured Photos"
    case albumList = "Albums", trips = "Trips", memories = "Memories", media = "Media Types"
    var id: Self { self }
    var protected: Bool { self == .trash || self == .hidden }
    var symbol: String {
        switch self {
        case .favorites: "heart"
        case .saved: "square.and.arrow.down"
        case .map: "map"
        case .videos: "video"
        case .screenshots: "camera.viewfinder"
        case .trash: "trash"
        case .hidden: "eye.slash"
        case .viewed: "clock"
        case .shared: "square.and.arrow.up"
        case .imports: "square.and.arrow.down.on.square"
        case .edited: "slider.horizontal.3"
        case .rated: "star"
        case .people: "person.2"
        case .duplicate: "plus.square.on.square"
        case .noAlbum: "rectangle.stack.badge.minus"
        case .photos: "photo"
        case .portraits: "person.crop.square"
        case .panorama: "pano"
        case .featured: "sparkles"
        case .albumList: "rectangle.stack"
        case .trips: "airplane"
        case .memories: "memories"
        case .media: "square.grid.2x2"
        }
    }
}

struct LibraryState: Codable, Sendable {
    var photos: [Photo] = []
    var albums: [Album] = []
    var shelves = Shelf.allCases
    var pins: [Folder] = [.favorites, .saved, .map, .videos, .screenshots, .trash]
    var collapsed: Set<Shelf> = []
    var columns = 3
    var showBadges = true
    var squareGrid = true
    var sortAdded = false
    var showScreenshots = true
    var recentQueries: [String] = []
    var lockCollections = true
    var showHidden = true
    var collectionColumns = 3
    var calendarCovers: [String: String]?
    var hasSeenWelcome = false
    // Optional so an existing catalog can be opened before the first sticker is saved.
    var cutouts: [PhotoCutout]?
    var savedSignatures: [SavedSignature]?
    var copyJob: PhotoCopyJob?
    var soundtracks: [MemoryTrack]?

    static func seeded(audible: Bool = false) throws -> Self {
        guard let url = Bundle.main.photoResource("sample-library.json")
        else { throw MediaError.missingResource }
        let sample = try JSONDecoder().decode([Sample].self, from: Data(contentsOf: url))
        let date = DateFormatter()
        date.locale = Locale(identifier: "en_US_POSIX")
        date.timeZone = TimeZone(secondsFromGMT: 0)
        date.dateFormat = "yyyy-MM-dd HH:mm"
        var state = LibraryState()
        state.photos = try sample.enumerated().map { index, row in
            guard let time = date.date(from: row.time) else { throw MediaError.missingResource }
            let movie = row.file.hasSuffix(".mp4")
            #if DEBUG
            if audible && row.file == "IMG_6376.mp4" {
                let clip = Sample(file: "OrbitExample.mp4", time: row.time,
                                  label: "Orbit with Blue Hour", tags: row.tags, place: row.place,
                                  author: row.author, source: row.source)
                guard Bundle.main.photoResource(clip.file) != nil else { throw MediaError.missingResource }
                return Photo(id: "IMG_6376", file: clip.file, originalName: clip.file, captured: time,
                             added: time, type: .video, duration: 12, width: 640, height: 360,
                             sample: clip, zoneID: "UTC")
            }
            #endif
            return Photo(id: String(row.file.prefix(8)), file: row.file, originalName: row.file,
                         captured: time, added: time, type: movie ? .video : .image,
                         duration: movie ? 12 : 0, width: movie ? 1280 : 1440,
                         height: movie ? 720 : 1080, sample: row, zoneID: "UTC")
        }
        return state
    }
}

enum MediaError: LocalizedError {
    case missingResource, unavailable, unreadable, cannotSave, brokenCatalog, failedToExport
    var errorDescription: String? {
        switch self {
        case .missingResource: "One or more bundled photos are unavailable."
        case .unavailable: "This item is unavailable. Try another photo or video."
        case .unreadable: "OpenPhotos couldn’t read this format."
        case .cannotSave: "Your latest change could not be saved. Check the free space on this device."
        case .brokenCatalog: "The library file could not be opened. It has been preserved on this device."
        case .failedToExport: "Couldn’t prepare this item for sharing. Try again."
        }
    }
}

@MainActor @Observable
final class Library {
    private(set) var state: LibraryState
    private(set) var loading = false
    var copying = false
    var pauseRequested = false
    var message: String?
    var copiedEdit: CopiedEdits?
    let root: URL
    private var isReadOnly = false
    private var catalog: URL { root.appendingPathComponent("catalog-v1.json") }
    private let fs = FileManager.default

    init() {
        let inputs = ProcessInfo.processInfo.arguments
        var testing = false
        #if DEBUG
        testing = inputs.contains("-fixture-library")
        #endif
        root = URL.applicationSupportDirectory.appendingPathComponent(testing ? "FixtureLibrary" : "Library", isDirectory: true)
        state = LibraryState()
        do {
            // UI runs have their own sandbox. A fixture reset never touches the user's catalog.
            if testing && inputs.contains("-reset-fixtures") && fs.fileExists(atPath: root.path) {
                try fs.removeItem(at: root)
            }
            try fs.createDirectory(at: root, withIntermediateDirectories: true)
            if fs.fileExists(atPath: catalog.path) {
                state = try JSONDecoder().decode(LibraryState.self, from: Data(contentsOf: catalog))
                for shelf in Shelf.allCases where !state.shelves.contains(shelf) {state.shelves.append(shelf)}
            } else {
                state = try .seeded(audible: testing && inputs.contains("-audible-example"))
                if testing && inputs.contains("-portrait-fixtures") {
                    // The archive editing tour uses a square portrait. Preserve the library used
                    // for comparisons with the installed application in every other launch.
                    let sample=Sample(file:"Portrait.jpg",time:"2026-10-03 13:15",label:"Studio portrait",
                                      tags:"portrait person blue",place:"",author:"Jonathan Wilson",
                                      source:"https://unsplash.com/photos/A_hJ5wTBi_c")
                    let date=Date(timeIntervalSince1970:1791033300)
                    state.photos.append(Photo(id:"Portrait",file:sample.file,originalName:sample.file,
                        captured:date,added:date,width:1440,height:1440,sample:sample,keywords:"portrait",zoneID:"UTC"))
                    #if DEBUG && targetEnvironment(simulator)
                    if inputs.contains("-grid-fixtures"), let portrait = state.photos.last {
                        state.photos = try StudioExamples.make(in: root, portrait: portrait, catalog: state.photos, screenStudies: true)
                    } else if inputs.contains("-selection-fixtures"), let portrait = state.photos.last {
                        state.photos = try StudioExamples.make(in: root, portrait: portrait, catalog: state.photos)
                    } else if inputs.contains("-memory-fixtures"), let portrait = state.photos.last {
                        state.photos = try StudioExamples.make(in: root, portrait: portrait, catalog: state.photos, memorySequence: true)
                    }
                    #endif
                    if inputs.contains("-small-fixtures"),
                       let index=state.photos.firstIndex(where:{$0.id=="Portrait"}) {
                        var first=state.photos[index]
                        first.captured=Date(timeIntervalSince1970:1684293360)
                        first.added=first.captured
                        first.zoneID="Asia/Singapore"
                        var others=Array(state.photos.dropLast().suffix(2))
                        for i in others.indices {
                            others[i].captured=first.captured.addingTimeInterval(Double(i+1)*86400)
                            others[i].added=others[i].captured
                        }
                        state.photos=[first]+others
                    }
                }
                #if DEBUG && targetEnvironment(simulator)
                if testing && inputs.contains("-memory-film-example") {
                    state.photos = state.photos.filter { ["IMG_6384", "IMG_6385", "IMG_6376"].contains($0.id) }
                    guard let file = Bundle.main.photoResource("Footsteps.m4a") else { throw MediaError.missingResource }
                    try fs.copyItem(at: file, to: root.appendingPathComponent("Morning Walk.m4a"))
                }
                if testing && inputs.contains("-reflection-example") {
                    state.photos = [try ReflectionExample.make(in: root)]
                }
                #endif
                if testing && inputs.contains("-empty-fixtures") { state.photos = [] }
                if testing && !inputs.contains("-welcome") { state.hasSeenWelcome = true }
                try persist(state)
            }
            removeExpired()
        } catch {
            isReadOnly = true
            message = MediaError.brokenCatalog.localizedDescription
        }
    }

    var visible: [Photo] {
        let rows = state.photos.filter(\.visible)
        return state.sortAdded ? rows.sorted { $0.added < $1.added } : rows.sorted { $0.captured < $1.captured }
    }
    var albums: [Album] { state.albums.filter { !$0.memory && $0.sharePlan == nil } }
    var sharedAlbums: [Album] { state.albums.filter { $0.sharePlan != nil } }
    var memories: [Album] { state.albums.filter(\.memory) }
    func photo(_ id: String) -> Photo? { state.photos.first { $0.id == id } }
    func addExamples(limit:Int) {
        do {
            let examples=try LibraryState.seeded()
            let known=Set(state.photos.map(\.id))
            let rows=examples.photos.reversed().filter{!known.contains($0.id) && !$0.isVideo}.prefix(max(0,limit))
            if rows.isEmpty {
                message="All examples are already in the library, Hidden, or Recently Deleted."
                return
            }
            change {$0.photos.append(contentsOf:rows)}
        } catch {message=error.localizedDescription}
    }
    func items(_ album: Album) -> [Photo] {
        let mapped = Dictionary(uniqueKeysWithValues: visible.map { ($0.id, $0) })
        return album.items.compactMap { mapped[$0] }
    }

    func items(_ folder: Folder) -> [Photo] {
        switch folder {
        case .trash: state.photos.filter { $0.deletedAt != nil }.sorted { ($0.deletedAt ?? .distantPast) < ($1.deletedAt ?? .distantPast) }
        case .hidden: state.photos.filter { $0.hidden && $0.deletedAt == nil }
        case .favorites: visible.filter(\.favorite)
        case .saved: Array(visible.sorted { $0.added < $1.added }.suffix(50))
        case .videos: visible.filter(\.isVideo)
        case .screenshots: visible.filter(\.isScreenshot)
        case .edited: visible.filter(\.edited)
        case .rated: visible.filter { $0.rating > 0 }.sorted { $0.rating < $1.rating }
        case .viewed: visible.filter { $0.viewed != nil }.sorted { ($0.viewed ?? .distantPast) < ($1.viewed ?? .distantPast) }
        case .shared: visible.filter { $0.shared != nil }.sorted { ($0.shared ?? .distantPast) < ($1.shared ?? .distantPast) }
        case .imports: visible.filter { $0.sample == nil }
        case .map, .trips: visible.filter { !$0.place.isEmpty }
        case .memories: memories.flatMap { items($0) }
        case .albumList: albums.flatMap { items($0) }
        case .media: visible
        case .people: visible.filter(\.isPetOrPerson)
        case .noAlbum: visible.filter { item in !albums.contains { $0.items.contains(item.id) } }
        case .photos: visible.filter { !$0.isVideo }
        case .portraits: visible.filter { $0.tags.contains("portrait") }
        case .panorama: visible.filter { $0.width > 2 * $0.height }
        case .featured: featured
        case .duplicate: Dictionary(grouping: visible, by: \.file).values.filter { $0.count > 1 }.flatMap { $0 }.sorted { $0.added < $1.added }
        }
    }

    private var featured: [Photo] {
        let candidates = visible.filter { !$0.isVideo && !$0.isScreenshot && $0.excludedFromFeatured != true }
        let ranked = candidates.sorted { a, b in
            if a.favorite != b.favorite { return !a.favorite }
            if a.rating != b.rating { return a.rating < b.rating }
            return a.captured < b.captured
        }
        return Array(ranked.suffix(12))
    }

    func mediaURL(_ photo: Photo, original: Bool = false) -> URL {
        if !original, let trim = photo.trimmedFile { return root.appendingPathComponent(trim) }
        if let sample = photo.sample,
           let file = Bundle.main.photoResource(sample.file) { return file }
        return root.appendingPathComponent(photo.file)
    }

    private func persist(_ next: LibraryState) throws {
        try JSONEncoder().encode(next).write(to: catalog, options: [.atomic, .completeFileProtection])
    }

    @discardableResult
    func change(_ operation: (inout LibraryState) -> Void) -> Bool {
        guard !isReadOnly else {
            message = MediaError.brokenCatalog.localizedDescription
            return false
        }
        var next = state
        operation(&next)
        do {
            try persist(next)
            state = next
            return true
        } catch {
            message = MediaError.cannotSave.localizedDescription
            return false
        }
    }

    @discardableResult
    func update(_ ids: Set<String>, _ operation: (inout Photo) -> Void) -> Bool {
        change { next in
            for i in next.photos.indices where ids.contains(next.photos[i].id) {
                operation(&next.photos[i])
            }
        }
    }

    func createAlbum(_ name: String, ids: [String]) -> Bool {
        let title = name.trimmingCharacters(in: .whitespacesAndNewlines)
        var seen = Set<String>()
        let distinct = ids.filter { seen.insert($0).inserted }
        return change { $0.albums.append(Album(name: title.isEmpty ? "Untitled" : title, items: distinct)) }
    }

    func add(_ ids: [String], to albumID: String) -> Bool {
        guard let index = state.albums.firstIndex(where: { $0.id == albumID }) else { return false }
        let available = Set(state.photos.filter { $0.deletedAt == nil }.map(\.id))
        guard ids.allSatisfy(available.contains) else { return false }
        var membership = Set(state.albums[index].items)
        let fresh = ids.filter { membership.insert($0).inserted }
        if fresh.isEmpty { return true }
        return change { $0.albums[index].items.append(contentsOf: fresh) }
    }

    func duplicate(_ ids: Set<String>) {
        change { next in
            let copies = next.photos.filter { ids.contains($0.id) }.map { item -> Photo in
                var copy = item
                copy.id = UUID().uuidString
                copy.added = .now
                copy.viewed = nil
                copy.shared = nil
                return copy
            }
            next.photos.append(contentsOf: copies)
        }
    }

    func moveToTrash(_ ids: Set<String>) { update(ids) { $0.deletedAt = .now } }
    func recover(_ ids: Set<String>) { update(ids) { $0.deletedAt = nil } }

    func purge(_ ids: Set<String>) {
        let victims = state.photos.filter { ids.contains($0.id) && $0.deletedAt != nil }
        guard !victims.isEmpty else { return }
        let files = Set(victims.flatMap { [$0.sample == nil ? $0.file : nil, $0.trimmedFile].compactMap { $0 } })
        let removed = Set(victims.map(\.id))
        if change({ next in
            next.photos.removeAll { removed.contains($0.id) }
            next.cutouts?.removeAll { removed.contains($0.source) }
            for i in next.albums.indices { next.albums[i].items.removeAll { removed.contains($0) } }
        }) {
            for file in files { removeUnused(file) }
            PhotoRenderer.clearCache()
        }
    }

    func removeUnused(_ name: String) {
        guard !state.photos.contains(where: { $0.file == name || $0.trimmedFile == name }),
              !name.contains("/"), !name.hasPrefix("."), name != catalog.lastPathComponent else { return }
        let target = root.appendingPathComponent(name)
        guard fs.fileExists(atPath: target.path) else { return }
        do { try fs.removeItem(at: target) }
        catch { message = "A local media file could not be removed." }
    }

    func removeExpired() {
        purge(Set(state.photos.filter { $0.timeRemaining == 0 && $0.deletedAt != nil }.map(\.id)))
    }

    func remember(_ query: String) {
        let term = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !term.isEmpty else { return }
        change { state in
            state.recentQueries.removeAll { $0.caseInsensitiveCompare(term) == .orderedSame }
            state.recentQueries.insert(term, at: 0)
            state.recentQueries = Array(state.recentQueries.prefix(8))
        }
    }

    func importItems(_ choices: [PhotosPickerItem]) async {
        guard !choices.isEmpty else { return }
        loading = true
        defer { loading = false }
        var failed = 0
        for item in choices {
            do {
                guard let payload = try await item.loadTransferable(type: PickedFile.self) else { throw MediaError.unavailable }
                defer { try? fs.removeItem(at: payload.url) }
                let photo = try await MediaImport.read(payload, in: root)
                if !change({ $0.photos.append(photo) }) { removeUnused(photo.file); failed += 1 }
            } catch { failed += 1 }
        }
        if failed > 0 { message = "\(failed) of \(choices.count) items couldn’t be imported. Check that the originals are available and try again." }
    }

    func storeFrame(_ image: UIImage, from movie: Photo) -> Bool {
        // Capture can finish after the source is hidden, removed or moved to Recently Deleted.
        guard let current = photo(movie.id), current.isVideo, current.deletedAt == nil else {
            message = MediaError.unavailable.localizedDescription
            return false
        }
        let key = UUID().uuidString + ".jpg"
        do {
            guard let data = image.jpegData(compressionQuality: 0.98) else { throw MediaError.failedToExport }
            try data.write(to: root.appendingPathComponent(key), options: [.atomic, .completeFileProtection])
            var frame = Photo(file: key, originalName: "Frame \(movie.originalName).jpg", captured: .now,
                              added: .now, width: Int(image.size.width), height: Int(image.size.height))
            frame.hidden = current.hidden || movie.hidden
            #if DEBUG && targetEnvironment(simulator)
            if root.lastPathComponent == "FixtureLibrary", let sample = current.sample,
               sample.file == current.file, current.file == movie.file,
               Bundle.main.photoResource(sample.file) != nil {
                frame.exampleFrameSource = current.id
            }
            #endif
            guard change({ $0.photos.append(frame) }) else { removeUnused(key); return false }
            return true
        } catch {
            removeUnused(key)
            message = error.localizedDescription
            return false
        }
    }
}

struct PickedFile: Transferable {
    let url: URL
    let name: String
    let movie: Bool

    private static func accept(_ file: ReceivedTransferredFile, movie: Bool) throws -> Self {
        let ext = file.file.pathExtension.isEmpty ? (movie ? "mov" : "jpg") : file.file.pathExtension
        let target = URL.temporaryDirectory.appendingPathComponent(UUID().uuidString).appendingPathExtension(ext)
        try FileManager.default.copyItem(at: file.file, to: target)
        return .init(url: target, name: file.file.lastPathComponent, movie: movie)
    }

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(importedContentType: .movie) { try Self.accept($0, movie: true) }
        FileRepresentation(importedContentType: .image) { try Self.accept($0, movie: false) }
    }
}

enum MediaImport {
    static func read(_ file: PickedFile, in root: URL) async throws -> Photo {
        let key = UUID().uuidString + "." + file.url.pathExtension
        var photo = Photo(file: key, originalName: file.name, captured: .now, added: .now, width: 0, height: 0)
        if file.movie {
            let asset = AVURLAsset(url: file.url)
            let length = try await asset.load(.duration).seconds
            guard length.isFinite, length > 0, let track = try await asset.loadTracks(withMediaType: .video).first else { throw MediaError.unreadable }
            let size = try await track.load(.naturalSize)
            let transform = try await track.load(.preferredTransform)
            let dimensions = size.applying(transform)
            photo.type = .video
            photo.duration = length
            photo.width = Int(abs(dimensions.width))
            photo.height = Int(abs(dimensions.height))
            if let dateItem = try? await asset.load(.creationDate), let date = try? await dateItem.load(.dateValue) {
                photo.captured = date
            }
        } else {
            guard let source = CGImageSourceCreateWithURL(file.url as CFURL, nil),
                  let meta = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
                  let width = meta[kCGImagePropertyPixelWidth] as? Int,
                  let height = meta[kCGImagePropertyPixelHeight] as? Int else { throw MediaError.unreadable }
            let transpose = (meta[kCGImagePropertyOrientation] as? Int ?? 1) > 4
            photo.width = transpose ? height : width
            photo.height = transpose ? width : height
            photo.indexedText = await TextIndex.scan(file.url)
            photo.readMetadata(meta)
        }
        let target = root.appendingPathComponent(key)
        do {
            try FileManager.default.copyItem(at: file.url, to: target)
            try FileManager.default.setAttributes([.protectionKey: FileProtectionType.complete], ofItemAtPath: target.path)
        } catch {
            try? FileManager.default.removeItem(at: target)
            throw error
        }
        return photo
    }
}

extension Double {
    var playbackLabel: String {
        let total = self.isFinite ? max(0, Int(rounded(.towardZero))) : 0
        return total >= 3600
            ? String(format: "%d:%02d:%02d", total / 3600, total / 60 % 60, total % 60)
            : String(format: "%d:%02d", total / 60, total % 60)
    }
}

extension Array where Element == Photo {
    var summary: String {
        if isEmpty { return "No Items" }
        let label = allSatisfy(\.isVideo) ? "Video" : contains(where: \.isVideo) ? "Item" : "Photo"
        return "\(count) \(label)\(count == 1 ? "" : "s")"
    }
}
