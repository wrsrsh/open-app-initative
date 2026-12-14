import SwiftUI

struct Book: Identifiable, Codable, Hashable, Sendable {
    enum Kind: String, Codable, Sendable { case ebook = "Book", audio = "Audiobook", pdf = "PDF" }

    let id: String
    let title: String
    let author: String
    let genre: String
    let year: Int?
    let ink: UInt32
    let summary: String
    let kind: Kind
    let narrator: String?
    let imported: String?

    init(_ id: String, _ title: String, _ author: String, _ genre: String, _ year: Int?, _ ink: UInt32,
         _ summary: String, kind: Kind = .ebook, narrator: String? = nil, imported: String? = nil) {
        self.id = id
        self.title = title
        self.author = author
        self.genre = genre
        self.year = year
        self.ink = ink
        self.summary = summary
        self.kind = kind
        self.narrator = narrator
        self.imported = imported
    }

    #if DEBUG
    static let testImports = URL.applicationSupportDirectory.appending(path: "UITestBookImports")
    #endif

    var url: URL? {
        if let imported {
            #if DEBUG
            if Bookshelf.isStudying { return Self.testImports.appending(path: "\(id).\(imported)") }
            #endif
            return URL.applicationSupportDirectory.appending(path: "Books/\(id).\(imported)")
        }
        return Bundle.main.url(forResource: id == "prideAudio" ? "prideAudio01" : id, withExtension: kind == .audio ? "m4a" : "epub")
    }

    var tint: Color { Color(rgb: ink) }
    var credit: String { [title, author].joined(separator: " — ") }
    var publisher: String { imported != nil ? "Imported" : kind == .audio ? "LibriVox" : "Standard Ebooks" }
    var button: String { kind == .audio ? "Listen" : "Read" }

    static let catalog: [Book] = ([
        Book("pride", "Pride and Prejudice", "Jane Austen", "Romance", 1813, 0x933F26,
             """
             A Standard Ebooks edition.

             Five sisters, a house they cannot inherit, and two wealthy strangers with a habit of arriving at the wrong moment. Mrs. Bennet has a plan for all of them. Her daughter Elizabeth has her doubts.

             A ballroom slight sets Elizabeth against the famously reserved Mr. Darcy. When an officer tells a convincing story about his past, it seems to confirm everything she believes. Then a letter arrives, and Elizabeth must decide how much of her judgment belongs to her, and how much to her pride.

             Jane Austen gives even the smallest encounters a double edge. An invitation can be a challenge. A seat in a carriage can signal a change of fortune. A visit to a grand house can scramble an entire family’s plans.

             Throughout, Elizabeth and her sister Jane make a quiet pact to tell each other the truth. Watching what each is willing to say is one of the great pleasures of this novel.
             """),
        Book("gatsby", "The Great Gatsby", "F. Scott Fitzgerald", "Fiction & Literature", 1925, 0x174A67,
             "Nick Carraway’s new neighbor throws parties for half of New York, yet spends his evenings gazing across the bay. This slim novel traces the distance between a man and his carefully invented life."),
        Book("styles", "The Mysterious Affair at Styles", "Agatha Christie", "Mysteries & Thrillers", 1920, 0x6A303D,
             "At a crowded English country estate, the household’s formidable matriarch dies behind a locked door. Hercule Poirot’s first case turns on a teacup, a timetable, and the motives of a family."),
        Book("garden", "The Secret Garden", "Frances Hodgson Burnett", "Kids", 1911, 0x456446,
             "When Mary Lennox moves to the Yorkshire moors, a robin leads her to a forgotten door. On the other side, three children discover what a little care can bring back to life."),
        Book("frankenstein", "Frankenstein", "Mary Shelley", "Science Fiction & Fantasy", 1818, 0x244231,
             "A young student gives life to a creature he cannot bear to look at. From a ship in the Arctic, Victor Frankenstein tells the story of a discovery that leaves both maker and creation utterly alone."),
        Book("gulliver", "Gulliver’s Travels", "Jonathan Swift", "Fiction & Literature", 1726, 0x183E7B,
             "A ship’s surgeon finds his ideas about government, reason, and human nature tested in four very different countries. Swift’s satire keeps changing the scale on which we see ourselves."),
        Book("holmes", "The Adventures of Sherlock Holmes", "Arthur Conan Doyle", "Mysteries & Thrillers", 1892, 0x49524A,
             "A missing photograph, a peculiar job offer, and a Christmas goose lead to twelve ingenious cases recounted by Dr. Watson."),
        Book("dorian", "The Picture of Dorian Gray", "Oscar Wilde", "Fiction & Literature", 1890, 0x273536,
             "An artist paints a portrait of a beautiful young man. Over the years the face on the canvas records all the changes its sitter seems to escape."),
        Book("dalloway", "Mrs Dalloway", "Virginia Woolf", "Fiction & Literature", 1925, 0x794457,
             "Clarissa Dalloway goes out to buy flowers. Between the first chime of Big Ben and an evening party, Woolf follows the private thoughts that bind Londoners together."),
        Book("dracula", "Dracula", "Bram Stoker", "Horror", 1897, 0x702127,
             "A solicitor travels to Transylvania to help a count buy property in England. Letters, newspaper cuttings, and medical records assemble the terrifying account of what follows."),
        Book("time", "The Time Machine", "H. G. Wells", "Science Fiction & Fantasy", 1895, 0x574887,
             "A dinner party gathers to hear a time traveler describe a journey to the year 802,701. The first impression of an earthly paradise does not last long."),
        Book("treasure", "Treasure Island", "Robert Louis Stevenson", "Action & Adventure", 1883, 0x88774A,
             "A sea chest at the Admiral Benbow inn holds a map to a fortune. Young Jim Hawkins sets sail with a crew whose loyalties are as hard to chart as the island ahead."),
        Book("meditations", "Meditations", "Marcus Aurelius", "Non-Fiction", nil, 0x275C43,
             "A Roman emperor’s private notes on attention, duty, friendship, and the passing of time. Translated by George Long."),
        Book("walden", "Walden", "Henry David Thoreau", "Non-Fiction", 1854, 0x674526,
             "Thoreau builds a cabin beside a pond in Massachusetts. His record of the changing seasons doubles as an experiment in how little a person needs."),
        Book("douglass", "Narrative of the Life of Frederick Douglass", "Frederick Douglass", "Non-Fiction", 1845, 0x443939,
             "Douglass recounts his childhood, his struggle to learn to read, and his escape from slavery in this first autobiography."),
        Book("prideAudio", "Pride and Prejudice", "Jane Austen", "Romance", 1813, 0x669D8B,
             "Elizabeth Klett reads Austen’s tale of Elizabeth Bennet and Mr. Darcy in 61 chapters. The opening chapters are included. Other tracks download from the Internet Archive as you listen.",
             kind: .audio, narrator: "Elizabeth Klett"),
        Book("magi", "The Gift of the Magi", "O. Henry", "Short Stories", 1905, 0xA12832,
             "On Christmas Eve a young couple in New York have very little money and two treasured possessions. Each has a secret plan for a gift.", kind: .audio, narrator: "Betsie Bush"),
        Book("heart", "The Tell-Tale Heart", "Edgar Allan Poe", "Horror", 1843, 0x3F1A38,
             "A visitor explains, with unsettling precision, what happened in an old man’s room. Only one sound threatens to break the silence.", kind: .audio, narrator: "Don Morgan"),
        Book("cat", "The Black Cat", "Edgar Allan Poe", "Horror", 1843, 0x273649,
             "A condemned man looks back on two cats and a chain of disturbing events he insists can be explained.", kind: .audio, narrator: "Tom Yates")
    ] + poems).filter { $0.url != nil }
}

struct Annotation: Identifiable, Codable, Equatable {
    var id = UUID()
    let location: Int
    let length: Int
    let excerpt: String
    var color = 0
    var note = ""
}

struct ReadingState: Codable {
    var position: Int?
    var fraction = 0.0
    var bookmarks = [Int]()
    var annotations = [Annotation]()
    var completed: Date?
    var rating = 0
    var review: PrivateReview?
    var pastReviews: [PrivateReview]?
    var finishedYearOnly: Bool?
    var hidden: Bool?
    var copyRemoved: Bool?
    var preference: Int?
    var searchHistory: [String]?
}

struct PrivateReview: Codable, Equatable {
    var nickname: String?
    var title = ""
    var body = ""
    var date = Date()
    var rating: Int?
}

struct CollectionItem: Identifiable, Codable {
    var id = UUID()
    var name: String
    var members = [String]()
}

struct LibraryData: Codable {
    var welcomed = false
    var alerts = ReaderAlerts()
    var library = [String]()
    var recent = [String]()
    var want = [String]()
    var samples = [String]()
    var imports = [Book]()
    var reads = [String: ReadingState]()
    var collections = [CollectionItem]()
    var searches = [String]()
    var minutesGoal = 5
    var booksGoal = 3
    var dailyTime = [String: Int]()
    var preferences = ReaderPreferences()
    var themeSettings: [String: ReaderPreferences]?
    var displayAudio = true
    var sort = BookSort.recent
    var list = false
    var avatar = 0
    var audioRate: Float = 1
    var viewed: [String]?
    var displayName: String?
    var congratulated: [String]?
    var historicalGoals: [String: Int]?
    var shareReadingWidget: Bool?
    var dismissedReadingHint: Bool?
    var groupSeries: Bool?
    var removeFinishedDownloads: Bool?
    var hiddenShelves: Set<String>?
}

enum BookSort: String, CaseIterable, Codable {
    case recent = "Recent", title = "Title", author = "Author", manual = "Manually"
}

enum Destination: Hashable {
    case grid(String, [Book]), storeGenre(String, Bool)
    case bestseller(Book)
    case rankings(Bool, ChartSelection)
    case details(Book), list(String, [Book]), genre(String), collections, collection(UUID), shelf(Shelf), goals
    case series(Bool), author(String), reviews(Book), charts(Bool), feature(Feature), bestsellers
}

enum Shelf: String, CaseIterable, Identifiable {
    case want = "Want to Read", finished = "Finished", samples = "My Samples", books = "Books"
    case audio = "Audiobooks", pdf = "PDFs", local = "Downloaded", notes = "Notes & Highlights"
    var id: String { rawValue }
    var icon: String {
        switch self {
        case .want: "bookmark"
        case .finished: "checkmark.circle"
        case .samples: "doc.text"
        case .books: "book"
        case .audio: "headphones"
        case .pdf: "doc.richtext"
        case .local: "arrow.down.circle"
        case .notes: "highlighter"
        }
    }
}

@MainActor @Observable
final class Bookshelf {
    enum Tab: Hashable { case home, library, store, audio, search }
    private let preferences: UserDefaults
    private static let readerKey = "OpenAppleBooks.library.v1"
    private static let guestKey = "OpenAppleBooks.guest.v1"
    private static let selectionKey = "OpenAppleBooks.guestSelected"
    private(set) var guest = false
    private var key: String { guest ? Self.guestKey : Self.readerKey }
    nonisolated static var isStudying: Bool {
        #if DEBUG
        ProcessInfo.processInfo.arguments.contains("-BooksUITest")
        #else
        false
        #endif
    }
    var data: LibraryData {
        didSet {
            if let encoded = try? JSONEncoder().encode(data) { preferences.set(encoded, forKey: key) }
            if oldValue.shareReadingWidget == true || data.shareReadingWidget == true { syncReadingWidget() }
        }
    }
    var tab: Tab = .home
    var reader: Book?
    var playerVisible = false
    var accountVisible = false
    var adding: Book?
    var removing: Book?
    var editingDate: Book?
    var reviewing: Book?
    var notification: ShelfNotice?
    var alert: String?
    var noteLocation: Int?
    let player = ListeningSession()
    @ObservationIgnored var activeReadingID: String?
    @ObservationIgnored var foreground = true
    @ObservationIgnored var lastWidgetSummary: ReadingWidgetModel?
    @ObservationIgnored var widgetInitialized = false

    init() {
        // Separate assertion fixtures keep test launches away from the reader's real library.
        let arguments = ProcessInfo.processInfo.arguments
        let testing = Self.isStudying
        let store = testing ? UserDefaults(suiteName: "org.openapps.OpenAppleBooks.ui")! : .standard
        preferences = store
        if testing && arguments.contains("-FreshLibrary") {
            for id in [Self.readerKey, Self.guestKey, Self.selectionKey] { store.removeObject(forKey: id) }
            #if DEBUG
            try? FileManager.default.removeItem(at: Book.testImports)
            #endif
        }
        let restoredGuest = store.bool(forKey: Self.selectionKey)
        guest = restoredGuest
        if let saved = store.data(forKey: restoredGuest ? Self.guestKey : Self.readerKey),
           let state = try? JSONDecoder().decode(LibraryData.self, from: saved) {
            data = state
        } else {
            var initial = LibraryData()
            #if DEBUG
            if testing && !arguments.contains("-EmptyLibrary") {
                initial.library = ["prideAudio", "gatsby", "garden", "frankenstein"]
                initial.recent = ["prideAudio", "gatsby"]
                initial.want = ["pride", "holmes", "dorian", "treasure"]
                initial.reads["gatsby"] = ReadingState(fraction: 0.01)
                if arguments.contains("-SeriesShelf") {
                    initial.library = ["pride", "frankenstein", "dorian", "treasure"]
                    initial.samples = ["gatsby", "garden"]
                    initial.recent = initial.samples
                    initial.reads["gatsby"] = ReadingState(position: 0, completed: Date(timeIntervalSince1970: 1_740_000_000))
                    initial.collections = [CollectionItem(name: "2024 Reads", members: ["garden"])]
                    initial.groupSeries = true
                    if arguments.contains("-UnfiledSeries") {
                        initial.want.removeAll()
                        initial.collections.removeAll()
                    }
                }
            }
            #endif
            data = initial
        }
        if testing && arguments.contains("-SkipWelcome") { data.welcomed = true }
        #if DEBUG
        if testing, arguments.contains("-FreshLibrary"), arguments.contains("-LocalRecording") {
            do { addImport(try PublicationImporter.localRecordingFixture()) }
            catch { alert = error.localizedDescription }
        }
        if testing, arguments.contains("-FreshLibrary"),
           arguments.contains("-NearGoal") || arguments.contains("-CompletedGoal") {
            let now = Date()
            let seconds = data.minutesGoal * 60
            let today = dayKey(now)
            data.dailyTime[today] = seconds - (arguments.contains("-NearGoal") ? 7 : 0)
            if let previous = Calendar.current.date(byAdding: .day, value: -1, to: now) {
                let yesterday = dayKey(previous)
                data.dailyTime[yesterday] = seconds
                data.historicalGoals = [yesterday: data.minutesGoal, today: data.minutesGoal]
            }
        }
        #endif
        player.shelf = self
        syncReadingWidget()
        // One clock owns both media. A full-screen reader may hide its presenting tab view.
        Task { [weak self] in
            while !Task.isCancelled {
                do { try await Task.sleep(for: .seconds(1)) } catch { return }
                guard let self else { return }
                let reading = self.foreground && self.activeReadingID != nil && self.activeReadingID == self.reader?.id
                if reading || self.player.isPlaying { self.tick() }
            }
        }
    }

    func switchReader(toGuest: Bool) {
        guard guest != toGuest else { return }
        let destination = toGuest ? Self.guestKey : Self.readerKey
        var incoming = LibraryData()
        if let record = preferences.data(forKey: destination) {
            guard let saved = try? JSONDecoder().decode(LibraryData.self, from: record) else {
                accountVisible = false
                alert = "That library can’t be opened. Your current library stays selected."
                return
            }
            incoming = saved
        }
        incoming.welcomed = true
        player.close()
        guard let encoded = try? JSONEncoder().encode(data) else {
            accountVisible = false
            alert = "Your reading record couldn’t be saved. The library hasn’t changed."
            return
        }
        preferences.set(encoded, forKey: key)
        reader = nil
        noteLocation = nil
        activeReadingID = nil
        adding = nil
        removing = nil
        editingDate = nil
        reviewing = nil
        playerVisible = false
        accountVisible = false
        notification = nil
        tab = .home
        guest = toGuest
        data = incoming
        syncReadingWidget()
        preferences.set(toGuest, forKey: Self.selectionKey)
        data.alerts.schedule()
    }

    var all: [Book] { data.imports + Book.catalog }
    var library: [Book] { visibleBooks(data.library) }
    var recent: [Book] { visibleBooks(data.recent) }
    var wants: [Book] { visibleBooks(data.want) }
    var hidden: [Book] { all.filter { state($0).hidden == true } }
    var viewed: [Book] { visibleBooks(data.viewed ?? []) }
    var ebooks: [Book] { Book.catalog.filter { $0.kind == .ebook } }
    var audio: [Book] { Book.catalog.filter { $0.kind == .audio } }
    var recommendations: [Book] {
        var scores = [String: Int]()
        for item in recent { scores[item.genre, default: 0] += 1 }
        for item in all { scores[item.genre, default: 0] += 3 * (state(item).preference ?? 0) }
        return ebooks.filter {
            !owns($0) && !data.want.contains($0.id) && state($0).preference != -1 && state($0).hidden != true
        }.sorted { scores[$0.genre, default: 0] > scores[$1.genre, default: 0] }
    }
    func visibleBooks(_ ids: [String]) -> [Book] { books(ids).filter { state($0).hidden != true } }
    func books(_ ids: [String]) -> [Book] {
        let byID = Dictionary(uniqueKeysWithValues: all.map { ($0.id, $0) })
        return ids.compactMap { byID[$0] }
    }
    func state(_ book: Book) -> ReadingState { data.reads[book.id] ?? ReadingState() }
    func owns(_ book: Book) -> Bool { data.library.contains(book.id) }
    func isSample(_ book: Book) -> Bool { data.samples.contains(book.id) && !owns(book) }
    func items(in group: Shelf) -> [Book] {
        switch group {
        case .want: wants
        case .finished: all.filter { state($0).completed != nil && state($0).hidden != true }.sorted {
            (state($0).completed ?? .distantPast) > (state($1).completed ?? .distantPast)
        }
        case .samples: visibleBooks(data.samples)
        case .books: library.filter { $0.kind == .ebook }
        case .audio: library.filter { $0.kind == .audio }
        case .pdf: library.filter { $0.kind == .pdf }
        case .local: library.filter { state($0).copyRemoved != true }
        case .notes: all.filter { !state($0).annotations.isEmpty && state($0).hidden != true }
        }
    }

    func addImport(_ book: Book) {
        data.imports.insert(book, at: 0)
        acquire(book)
    }

    func acquire(_ book: Book) {
        if state(book).hidden == true { setHidden(book, false) }
        if !owns(book) { data.library.insert(book.id, at: 0) }
        // Owning an edition and intending to read it are independent states.
        // The reader can clear Want to Read here or by marking the book finished.
        data.samples.removeAll { $0 == book.id }
    }

    func toggleWant(_ book: Book) {
        if state(book).hidden == true { setHidden(book, false) }
        if data.want.contains(book.id) { data.want.removeAll { $0 == book.id } }
        else { data.want.insert(book.id, at: 0); notification = .added }
    }

    func toggleFinished(_ book: Book) {
        var status = state(book)
        status.completed = status.completed == nil ? .now : nil
        status.finishedYearOnly = nil
        data.reads[book.id] = status
        if status.completed != nil { data.want.removeAll { $0 == book.id } }
        if owns(book) || isSample(book) {
            data.recent = [book.id] + data.recent.filter { $0 != book.id }
        }
        releaseFinishedCopy(book)
    }

    func releaseFinishedCopy(_ book: Book) {
        guard data.removeFinishedDownloads == true, state(book).completed != nil,
              reader != book, hasCopy(book) else { return }
        offload(book)
    }

    func setHidden(_ book: Book, _ hidden: Bool) {
        if hidden && player.book == book { player.close() }
        data.reads[book.id, default: ReadingState()].hidden = hidden
        if hidden { notification = ShelfNotice(title: "Hidden from Library") }
    }

    func viewed(_ book: Book) {
        let old = data.viewed ?? []
        guard old.first != book.id else { return }
        data.viewed = [book.id] + Array(old.filter { $0 != book.id }.prefix(11))
    }

    func suggest(_ book: Book, value: Int) {
        data.reads[book.id, default: ReadingState()].preference = value
        notification = .suggestions(value)
    }

    func open(_ book: Book, sample: Bool = false, anchor: Int? = nil) {
        guard book.url != nil else { alert = BookError.missing.localizedDescription; return }
        if state(book).hidden == true { setHidden(book, false) }
        if sample && !owns(book) && !isSample(book) { data.samples.insert(book.id, at: 0) }
        if !owns(book) && !isSample(book) { acquire(book) }
        data.recent.removeAll { $0 == book.id }
        data.recent.insert(book.id, at: 0)
        if book.kind == .audio {
            do { try player.load(book); playerVisible = true }
            catch { alert = error.localizedDescription }
        } else {
            noteLocation = anchor
            reader = book
        }
    }

    func remove(_ book: Book) {
        if player.book == book { player.close() }
        do { try readingCopy(book)?.remove() }
        catch { alert = error.localizedDescription; return }
        if book.imported != nil, let url = book.url, FileManager.default.fileExists(atPath: url.path) {
            do { try FileManager.default.removeItem(at: url) }
            catch { alert = error.localizedDescription; return }
        }
        var next = data
        next.library.removeAll { $0 == book.id }
        next.recent.removeAll { $0 == book.id }
        next.viewed?.removeAll { $0 == book.id }
        next.samples.removeAll { $0 == book.id }
        next.imports.removeAll { $0.id == book.id }
        next.want.removeAll { $0 == book.id }
        next.reads[book.id] = nil
        for index in next.collections.indices { next.collections[index].members.removeAll { $0 == book.id } }
        data = next
    }

    func update(_ book: Book, position: Int, fraction: Double) {
        var state = state(book)
        state.position = max(0, position)
        state.fraction = max(0, min(fraction, 1))
        data.reads[book.id] = state
    }

    func bookmark(_ book: Book, at location: Int) {
        var items = state(book).bookmarks
        if items.contains(location) { items.removeAll { $0 == location } } else { items.append(location) }
        data.reads[book.id, default: ReadingState()].bookmarks = items.sorted()
    }

    func annotate(_ book: Book, _ annotation: Annotation, remove: Bool = false) {
        var annotations = state(book).annotations.filter { $0.id != annotation.id }
        if !remove { annotations.append(annotation) }
        data.reads[book.id, default: ReadingState()].annotations = annotations.sorted { $0.location < $1.location }
    }

    func recordQuery(_ text: String) {
        let query = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return }
        let older = data.searches.filter { $0.caseInsensitiveCompare(query) != .orderedSame }
        data.searches = Array(([query] + older).prefix(8))
    }

    func chooseTheme(_ theme: ReaderTheme) {
        let current = data.preferences
        guard current.theme != theme else { return }
        var styles = data.themeSettings ?? [:]
        styles[current.theme.rawValue] = current
        var restored = styles[theme.rawValue] ?? ReaderPreferences()
        restored.theme = theme
        if styles[theme.rawValue] == nil {
            restored.points = current.points
            if theme == .paper { restored.face = "Iowan Old Style" }
        }
        restored.turn = current.turn
        restored.mode = current.mode
        restored.bothMargins = current.bothMargins
        restored.guideDimming = current.guideDimming
        restored.brightness = current.brightness
        data.themeSettings = styles
        data.preferences = restored
    }

    func dayKey(_ date: Date) -> String {
        String(Int(Calendar.current.startOfDay(for: date).timeIntervalSince1970))
    }
    var today: Int { data.dailyTime[dayKey(.now)] ?? 0 }
    func targetMinutes(for day: String) -> Int {
        if day == dayKey(.now) { return data.minutesGoal }
        return data.historicalGoals?[day] ?? data.minutesGoal
    }
    func hasReachedGoal(on date: Date) -> Bool {
        let day = dayKey(date)
        return (data.dailyTime[day] ?? 0) >= targetMinutes(for: day) * 60
    }
    var longestStreak: Int {
        let calendar = Calendar.current
        var best = 0
        var count = 0
        var last: Date?
        let dates = data.dailyTime.compactMap { day, seconds -> Date? in
            guard seconds >= targetMinutes(for: day) * 60, let value = TimeInterval(day) else { return nil }
            return Date(timeIntervalSince1970: value)
        }.sorted()
        for day in dates {
            if let last, calendar.isDate(last, inSameDayAs: day) { continue }
            if let last, let following = calendar.date(byAdding: .day, value: 1, to: last),
               calendar.isDate(following, inSameDayAs: day) { count += 1 }
            else { count = 1 }
            best = max(count, best)
            last = day
        }
        return best
    }
    var thisYear: [Book] {
        all.filter {
            guard let date = state($0).completed else { return false }
            return Calendar.current.isDate(date, equalTo: .now, toGranularity: .year) && state($0).hidden != true
        }
    }
    func updateDailyGoal(_ value: Int) {
        let minutes = max(1, min(180, value))
        let key = dayKey(.now)
        var updated = data
        updated.minutesGoal = minutes
        var targets = updated.historicalGoals ?? [:]
        targets[key] = minutes
        updated.historicalGoals = targets
        data = updated
    }

    func tick() {
        let key = dayKey(.now)
        data.dailyTime[key, default: 0] += 1
        if data.historicalGoals?[key] != data.minutesGoal {
            var targets = data.historicalGoals ?? [:]
            targets[key] = data.minutesGoal
            data.historicalGoals = targets
        }
        if today == data.minutesGoal * 60, data.congratulated?.contains(key) != true {
            data.congratulated = [key] + Array((data.congratulated ?? []).prefix(30))
            data.alerts.congratulate(minutes: data.minutesGoal)
        }
    }
}
