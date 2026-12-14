import SwiftUI

@main
struct OpenAppleBooks: App {
    @UIApplicationDelegateAdaptor(BooksRotation.self) private var rotation
    @State private var shelf = Bookshelf()

    init() {
        let appearance = UINavigationBarAppearance()
        appearance.configureWithDefaultBackground()
        for style: UIFont.TextStyle in [.largeTitle, .headline] {
            let size = UIFont.preferredFont(forTextStyle: style).pointSize
            let base = UIFont.systemFont(ofSize: size, weight: .bold).fontDescriptor
            let font = UIFont(descriptor: base.withDesign(.serif) ?? base, size: size)
            if style == .largeTitle { appearance.largeTitleTextAttributes = [.font: font] }
            else { appearance.titleTextAttributes = [.font: font] }
        }
        UINavigationBar.appearance().standardAppearance = appearance
        let clear = appearance.copy()
        clear.configureWithTransparentBackground()
        UINavigationBar.appearance().scrollEdgeAppearance = clear
    }

    var body: some Scene {
        WindowGroup {
            BooksTabs()
                .id(shelf.guest)
                .environment(shelf)
                .tint(.primary)
        }
    }
}

struct MiniPlayerAccessory: ViewModifier {
    let book: Book?
    @ViewBuilder func body(content: Content) -> some View {
        if #available(iOS 26.1, *) {
            content.tabViewBottomAccessory(isEnabled: book != nil) {
                if let book { MiniPlayer(book: book) }
            }
        } else if let book {
            content.tabViewBottomAccessory { MiniPlayer(book: book) }
        } else { content }
    }
}

struct BooksTabs: View {
    @Environment(Bookshelf.self) private var shelf
    @Environment(\.scenePhase) private var phase

    var body: some View {
        @Bindable var shelf = shelf
        TabView(selection: $shelf.tab) {
            Tab("Home", systemImage: "house.fill", value: Bookshelf.Tab.home) { route { HomeView() } }
            Tab("Library", systemImage: "books.vertical.fill", value: Bookshelf.Tab.library) { route { LibraryView() } }
            Tab("Book Store", systemImage: "bag.fill", value: Bookshelf.Tab.store) { route { BookStore(audio: false) } }
            if shelf.data.displayAudio {
                Tab("Audiobooks", systemImage: "headphones", value: Bookshelf.Tab.audio) { route { BookStore(audio: true) } }
            }
            Tab(value: Bookshelf.Tab.search, role: .search) { route { SearchView() } }
        }
        .modifier(MiniPlayerAccessory(book: shelf.player.book))
        .overlay(alignment: .center) {
            if let notice = shelf.notification { ShelfNoticeView(notice: notice) }
        }
        .sheet(isPresented: Binding(get: { !shelf.data.welcomed }, set: { if !$0 { shelf.data.welcomed = true } })) {
            Welcome()
        }
        .sheet(isPresented: $shelf.accountVisible) {
            if shelf.guest { ReaderReturn() } else { AccountView() }
        }
        .sheet(item: $shelf.adding) { CollectionChooser(book: $0) }
        .sheet(item: $shelf.editingDate) { FinishedDateSheet(book: $0) }
        .sheet(item: $shelf.reviewing) { ReviewComposer(book: $0) }
        .sheet(isPresented: $shelf.playerVisible) {
            if let book = shelf.player.book { PlayerView(book: book) }
        }
        .fullScreenCover(item: $shelf.reader) { book in
            if book.kind == .pdf { PDFReader(book: book) }
            else { ReaderView(book: book) }
        }
        .confirmationDialog("Remove from Library?", isPresented: Binding(
            get: { shelf.removing != nil }, set: { if !$0 { shelf.removing = nil } }),
                            presenting: shelf.removing) { book in
            if shelf.hasCopy(book) {
                Button("Remove Reading Copy") { shelf.offload(book) }
                    .accessibilityIdentifier("record.offload")
            }
            if shelf.state(book).hidden != true {
                Button("Hide Book") { shelf.setHidden(book, true) }
                    .accessibilityIdentifier("record.confirmHide")
            }
            Button("Delete from Library", role: .destructive) { shelf.remove(book) }
                .accessibilityIdentifier("record.confirmDelete")
            Button("Cancel", role: .cancel) {}
        } message: { book in
            if shelf.hasCopy(book) {
                Text("Remove the prepared text for “\(book.title)” to save space. Restore it later with notes and progress intact. Delete from Library also erases notes, progress and bookmarks.")
            } else {
                Text("Hiding keeps your reading history. Delete from Library removes “\(book.title)”, its in-app copy, notes, progress and bookmarks. The original file outside this app stays untouched.")
            }
        }
        .alert("Couldn’t Open Book", isPresented: Binding(
            get: { shelf.alert != nil }, set: { if !$0 { shelf.alert = nil } })) {
            Button("OK") { shelf.alert = nil }
        } message: { Text(shelf.alert ?? "") }
        .onChange(of: shelf.tab) { shelf.notification = nil }
        .onChange(of: shelf.reader) { previous, next in
            if let previous, next != previous { shelf.releaseFinishedCopy(previous) }
        }
        .onChange(of: phase, initial: true) { _, new in
            shelf.foreground = new == .active
            if new == .background { shelf.player.persist() }
            if new == .active { shelf.syncReadingWidget() }
        }
        .onOpenURL { shelf.openWidgetLink($0) }
    }

    private func route<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        NavigationStack {
            content().navigationDestination(for: Destination.self) { destination in
                switch destination {
                case .details(let book): BookDetail(book: book)
                case .grid(let title, let books): CatalogGridPage(title: title, books: books)
                case .storeGenre(let name, let audio): StoreGenrePage(genre: name, audio: audio)
                case .bestseller(let book): BookDetail(book: book, classics: true)
                case .list(let title, let books): BookList(title: title, books: books)
                case .genre(let genre): BookList(title: genre, books: Book.catalog.filter { $0.genre == genre })
                case .collections: CollectionsView()
                case .collection(let id): ShelfView(customID: id)
                case .shelf(let section): ShelfView(section: section)
                case .goals: GoalsView()
                case .series(let audio): SeriesPage(initialAudio: audio)
                case .author(let name): AuthorPage(name: name)
                case .reviews(let book): ReviewPage(book: book)
                case .charts(let audio): ChartsPage(audio: audio)
                case .rankings(let audio, let selection): ChartsPage(audio: audio, selection: selection)
                case .bestsellers: BestsellersPage()
                case .feature(let feature): FeaturePage(feature: feature)
                }
            }
        }
    }
}

struct AccountButton: View {
    @Environment(Bookshelf.self) private var shelf
    var body: some View {
        Button { shelf.accountVisible = true } label: {
            Image(systemName: shelf.guest ? "person.crop.circle.badge.plus" : AccountView.icons[shelf.data.avatar])
                .resizable().scaledToFit().frame(width: 30, height: 30)
                .foregroundStyle(.primary)
        }
        .accessibilityLabel(shelf.guest ? "Guest account" : "Account")
        .accessibilityIdentifier("books.account")
    }
}

struct AccountView: View {
    static let icons = ["person.crop.circle.fill", "leaf.circle.fill", "moon.stars.circle.fill", "sun.max.circle.fill", "pawprint.circle.fill"]
    static let names = ["Person", "Leaf", "Moon", "Sun", "Paw"]
    @Environment(Bookshelf.self) private var shelf
    @Environment(\.dismiss) private var dismiss
    @State private var signingOut = false
    @State private var readingCard = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    NavigationLink {
                        ReadingProfile()
                    } label: {
                        HStack(spacing: 14) {
                            Image(systemName: Self.icons[shelf.data.avatar]).resizable()
                                .frame(width: 54, height: 54).accessibilityHidden(true)
                            VStack(alignment: .leading, spacing: 3) {
                                Text(shelf.data.displayName ?? "Reader").font(.headline)
                                Text("On My iPhone").font(.subheadline).foregroundStyle(.secondary)
                            }
                        }.padding(.vertical, 4)
                    }
                }
                Section("My Library") {
                    NavigationLink { DownloadedAudio() } label: {
                        LabeledContent {
                            Text(String(shelf.player.localChapterNumbers.count))
                        } label: { Label("Offline Chapters", systemImage: "square.and.arrow.down") }
                    }
                    NavigationLink { AccountBooks(audio: false) } label: {
                        LabeledContent {
                            Text(String(shelf.library.filter { $0.kind != .audio }.count))
                        } label: { Label("Books", systemImage: "book") }
                    }.accessibilityIdentifier("account.books")
                    NavigationLink { AccountBooks(audio: true) } label: {
                        LabeledContent {
                            Text(String(shelf.library.filter { $0.kind == .audio }.count))
                        } label: { Label("Audiobooks", systemImage: "headphones") }
                    }.accessibilityIdentifier("account.audio")
                }
                Section {
                    NavigationLink("Notifications") { NotificationsView() }.accessibilityIdentifier("Notifications")
                }
                Section {
                    NavigationLink("Manage Hidden Books") { HiddenBookAccess() }.accessibilityIdentifier("account.hidden")
                } footer: { Text("Unhide books you have hidden.") }
                Section {
                    Button("Open a Book Card") { readingCard = true }.accessibilityIdentifier("account.card")
                    NavigationLink("Reading Goals") { GoalsView() }
                    NavigationLink("Reading Widgets") { ReadingWidgetGallery() }
                        .accessibilityIdentifier("account.widgets")
                }
                Section {
                    NavigationLink("Account Settings") { ReadingProfile() }.accessibilityIdentifier("account.settings")
                }
                Section {
                    Button("Sign Out") { signingOut = true }
                        .accessibilityIdentifier("account.leave")
                } footer: {
                    Text("Switch to a separate guest library. Both libraries stay on this iPhone.")
                }
                Section {
                    NavigationLink("Books and Recordings") {
                        List(Book.catalog) { book in
                            VStack(alignment: .leading, spacing: 4) {
                                Text(book.title).bold()
                                Text([book.author, book.narrator, book.publisher].compactMap { $0 }.joined(separator: " · "))
                                    .font(.subheadline).foregroundStyle(.secondary)
                            }
                        }.navigationTitle("Credits")
                    }
                } footer: {
                    Text("OpenAppleBooks stores your reading history and imported files on this device. This catalog is free. No Apple Account or payment is used.")
                }
            }
            .navigationTitle("Account")
            .navigationBarTitleDisplayMode(.inline)
            .sheet(isPresented: $readingCard) { ReadingCardScreen() }
            .confirmationDialog("Switch to Guest?", isPresented: $signingOut, titleVisibility: .visible) {
                Button("Use Guest Library") { shelf.switchReader(toGuest: true) }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("Your books and notes stay saved here. This switches reading profiles on this device.")
            }
            .toolbar { ToolbarItem(placement: .topBarTrailing) { CloseButton() } }
        }
    }
}

struct CloseButton: View {
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        Button("Close", systemImage: "xmark") { dismiss() }.labelStyle(.iconOnly)
    }
}

struct Cover: View {
    let book: Book
    var width: CGFloat
    var shadow = true
    var classics = false
    var describedAs: String?
    var square: Bool { book.kind == .audio }
    var height: CGFloat { width * (square ? 1 : book.id == "frankenstein" ? 1.56 : 1.48) }
    @State private var artwork: UIImage?
    @MainActor private static let cache = NSCache<NSString, UIImage>()

    private var art: JacketArt {
        JacketArt(id: book.id, title: book.title, audio: square, imported: book.imported != nil,
                  poem: book.poemLength != nil, classics: classics)
    }

    var body: some View {
        if let describedAs, let description = art.artworkDescription {
            jacket.accessibilityElement(children: .ignore)
                .accessibilityAddTraits(.isImage)
                .accessibilityLabel(description)
                .accessibilityIdentifier(describedAs)
        } else {
            jacket.accessibilityHidden(true)
        }
    }

    private var jacket: some View {
        ZStack {
            Rectangle().fill(book.tint.gradient)
            switch art {
            case .austen(let green): AustenJacket(width: width, audio: square, classics: green)
            case .alpine: AlpineJacket(width: width)
            case .eye: ModernCover(book: book, width: width)
            case .poem: PoetryCover(book: book, width: width)
            case .story: AudioArt(book: book, width: width)
            case .recording(let title): RecordingJacket(title: title, tint: book.tint, width: width)
            case .lettering: typographic
            case .publication:
                if let artwork {
                    Image(uiImage: artwork).resizable().scaledToFill()
                        .frame(width: width, height: height).clipped()
                } else { typographic }
            }
            if !square {
                LinearGradient(stops: [
                    .init(color: .black.opacity(0.33), location: 0),
                    .init(color: .white.opacity(0.3), location: 0.021),
                    .init(color: .black.opacity(0.14), location: 0.035),
                    .init(color: .white.opacity(0.22), location: 0.054),
                    .init(color: .clear, location: 0.063)
                ], startPoint: .leading, endPoint: .trailing)
            }
        }
        .frame(width: width, height: height)
        .clipShape(.rect(cornerRadius: square ? width * 0.035 : max(1, width * 0.012)))
        .shadow(color: .black.opacity(shadow ? 0.21 : 0), radius: width * 0.055, y: width * 0.063)
        .shadow(color: .black.opacity(shadow ? 0.11 : 0), radius: 1.6, y: 1)
        .task(id: book.id) {
            guard art == .publication else { return }
            let key = book.id as NSString
            if let cached = Self.cache.object(forKey: key) { artwork = cached; return }
            artwork = nil
            guard let url = book.url, url.pathExtension.lowercased() == "epub" else { return }
            let image = await Task.detached(priority: .userInitiated) { () -> UIImage? in
                guard let bytes = PublicationImporter.cover(url), let original = UIImage(data: bytes) else { return nil }
                return original.preparingThumbnail(of: CGSize(width: 540, height: 825))
            }.value
            guard !Task.isCancelled, let image else { return }
            Self.cache.setObject(image, forKey: key)
            artwork = image
        }
    }

    private var typographic: some View {
        ZStack {
            LinearGradient(colors: [book.tint.opacity(0.8), book.tint, .black.opacity(0.65)], startPoint: .top, endPoint: .bottom)
            Rectangle().stroke(.white.opacity(0.22), lineWidth: width / 300).padding(width * 0.05)
            VStack {
                Text(book.title).font(.system(size: width * 0.133, weight: .medium))
                    .lineLimit(5).minimumScaleFactor(0.43)
                Spacer(minLength: 0)
                Text(book.author).font(.system(size: width * 0.104, weight: .medium)).lineLimit(2)
                    .minimumScaleFactor(0.55).opacity(0.6)
            }
            .multilineTextAlignment(.center).foregroundStyle(.white)
            .padding(.horizontal, width * 0.085).padding(.vertical, width * 0.18)
        }
    }
}

private struct ModernCover: View {
    let book: Book
    let width: CGFloat
    var body: some View {
        ZStack {
            Color(rgb: 0x67DA59)
            Canvas { context, size in
                let center = CGPoint(x: size.width / 2, y: size.height * 0.56)
                let outer = size.width * 0.43
                var hex = Path()
                for i in 0..<6 {
                    let angle = Double(i) * .pi / 3
                    let point = CGPoint(x: center.x + cos(angle) * outer, y: center.y + sin(angle) * outer)
                    if i == 0 { hex.move(to: point) } else { hex.addLine(to: point) }
                }
                hex.closeSubpath()
                context.fill(hex, with: .color(.white))
                for i in 0..<360 {
                    let a = Double(i) * .pi / 180
                    let edge = outer * (0.57 + 0.14 * abs(cos(a * 19)))
                    var line = Path()
                    line.move(to: center)
                    line.addLine(to: CGPoint(x: center.x + cos(a) * edge, y: center.y + sin(a) * edge))
                    context.stroke(line, with: .color(.black.opacity(0.38 + 0.54 * abs(sin(a * 63)))), lineWidth: width / 240)
                }
                let eye = width * 0.108
                context.fill(Path(ellipseIn: CGRect(x: center.x-eye, y: center.y-eye, width: 2*eye, height: 2*eye)), with: .color(.black))
                context.fill(Path(ellipseIn: CGRect(x: center.x+eye/3, y: center.y-eye*0.9, width: eye*0.5, height: eye*0.5)), with: .color(.white))
            }
            VStack(alignment: .leading, spacing: 0) {
                Text(book.title).foregroundStyle(.white)
                Text(book.author).foregroundStyle(.black)
            }.font(.system(size: width * 0.095, weight: .black)).lineLimit(1).minimumScaleFactor(0.7)
                .padding(.horizontal, width * 0.09).padding(.top, width * 0.063)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
    }
}

private struct RecordingJacket: View {
    let title: String
    let tint: Color
    let width: CGFloat

    // A decorative sound wave. Rendering a thumbnail never decodes the recording.
    private static let peaks: [CGFloat] = [
        3, 6, 4, 10, 15, 9, 20, 14, 8, 4, 6, 10, 5, 8, 17, 24, 14, 20, 10,
        8, 5, 9, 13, 4, 6, 3, 8, 10, 14, 20, 14, 8, 12, 6, 4, 2
    ]

    var body: some View {
        ZStack {
            LinearGradient(colors: [tint, Color(rgb: 0x272650), Color(rgb: 0x111334)],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: width * 0.025) {
                    Image(systemName: "headphones")
                    Text("AUDIOBOOK").tracking(width * 0.008)
                }
                .font(.system(size: width * 0.046, weight: .bold))
                .foregroundStyle(Color(rgb: 0xD2D9FF))
                Spacer(minLength: width * 0.045)
                Text(title)
                    .font(.system(size: width * 0.122, weight: .semibold, design: .serif))
                    .lineLimit(3).minimumScaleFactor(0.54).foregroundStyle(.white)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Spacer(minLength: width * 0.05)
                Canvas { context, size in
                    let step = size.width / CGFloat(Self.peaks.count)
                    for (index, peak) in Self.peaks.enumerated() {
                        let height = size.height * peak / 24
                        let x = (CGFloat(index) + 0.5) * step
                        var bar = Path()
                        bar.move(to: CGPoint(x: x, y: (size.height - height) / 2))
                        bar.addLine(to: CGPoint(x: x, y: (size.height + height) / 2))
                        let ink = Color(rgb: index < 16 ? 0xA2F1E8 : 0xB3A9FF)
                        context.stroke(bar, with: .color(ink), style: StrokeStyle(lineWidth: step * 0.58, lineCap: .round))
                    }
                }.frame(height: width * 0.215)
            }.padding(width * 0.09)
        }.frame(width: width, height: width)
    }
}

private struct AudioArt: View {
    let book: Book
    let width: CGFloat
    var body: some View {
        let daylight = book.id == "magi"
        let title = book.title.uppercased()
        ZStack {
            VerseScene(id: book.id)
            VStack(spacing: 0) {
                Text(title)
                    .font(.system(size: width * 0.108, weight: .black, design: .serif))
                    .tracking(-width * 0.002).lineLimit(1).minimumScaleFactor(0.54)
                    .foregroundStyle(Color(rgb: daylight ? 0x18323C : 0xFFE9B7))
                    .frame(height: width * 0.21)
                Spacer(minLength: 0)
                Text(book.author.uppercased())
                    .font(.system(size: width * 0.067, weight: .semibold))
                    .tracking(width * 0.007).lineLimit(1).minimumScaleFactor(0.58)
                    .foregroundStyle(Color(rgb: 0xFBE7BC)).frame(height: width * 0.17)
            }.padding(.horizontal, width * 0.065)
        }.frame(width: width, height: width)
    }
}

struct BookMenu: View {
    @Environment(Bookshelf.self) private var shelf
    let book: Book
    var viewInStore = false
    var body: some View {
        let status = shelf.state(book)
        ShareLink(item: book.credit)
        Button { shelf.toggleWant(book) } label: {
            Label(shelf.data.want.contains(book.id) ? "Remove from Want to Read" : "Want to Read",
                  systemImage: shelf.data.want.contains(book.id) ? "bookmark.slash" : "bookmark")
        }
        Button { shelf.adding = book } label: { Label("Add to Collection", systemImage: "rectangle.stack.badge.plus") }
        Button { shelf.toggleFinished(book) } label: {
            Label(status.completed == nil ? "Mark as Finished" : "Mark as Still Reading", systemImage: "checkmark.circle")
        }.accessibilityIdentifier("record.finished")
        if status.completed != nil {
            Button("Edit Finished Date", systemImage: "calendar") { shelf.editingDate = book }
                .accessibilityIdentifier("record.date")
        }
        if viewInStore {
            NavigationLink(value: Destination.details(book)) {
                Label(book.imported == nil ? "View in Store" : "View Details", systemImage: "info.circle")
            }.accessibilityIdentifier("record.viewStore")
        }
        Button("Rate and Review", systemImage: "star.leadinghalf.filled") { shelf.reviewing = book }
            .accessibilityIdentifier("record.review")
        if book.imported == nil {
            Divider()
            Button(status.preference == 1 ? "Undo Suggest More" : "Suggest More", systemImage: status.preference == 1 ? "hand.thumbsup.fill" : "hand.thumbsup") {
                shelf.suggest(book, value: status.preference == 1 ? 0 : 1)
            }.accessibilityIdentifier("record.moreLike")
            Button(status.preference == -1 ? "Undo Suggest Less" : "Suggest Less", systemImage: status.preference == -1 ? "hand.thumbsdown.fill" : "hand.thumbsdown") {
                shelf.suggest(book, value: status.preference == -1 ? 0 : -1)
            }.accessibilityIdentifier("record.lessLike")
        }
        if shelf.data.recent.contains(book.id) {
            Button("Remove from Continue", systemImage: "minus.circle") {
                shelf.data.recent.removeAll { $0 == book.id }
            }.accessibilityIdentifier("record.removeContinue")
        }
        if shelf.owns(book) || shelf.isSample(book) {
            Divider()
            if !viewInStore || status.hidden == true {
                Button(status.hidden == true ? "Unhide" : "Hide from Library", systemImage: "eye.slash") {
                    shelf.setHidden(book, status.hidden != true)
                }
            }
            Button(role: .destructive) { shelf.removing = book } label: { Label("Remove", systemImage: "trash") }
                .accessibilityIdentifier("record.remove")
        } else {
            Button { shelf.acquire(book) } label: { Label("Add to Library", systemImage: "plus") }
        }
    }
}

struct MoreButton: View {
    let book: Book
    var body: some View {
        Menu {
            BookMenu(book: book, viewInStore: true)
        } label: {
            Image(systemName: "ellipsis").font(.body.bold()).frame(width: 34, height: 34).contentShape(Rectangle())
        }
        .accessibilityLabel("More about \(book.title)")
        .accessibilityIdentifier("more.\(book.id)")
    }
}

struct BookRow: View {
    @Environment(Bookshelf.self) private var shelf
    let book: Book
    var openOnTap = false
    var body: some View {
        HStack(spacing: 14) {
            Group {
                if openOnTap { Button { shelf.open(book) } label: { label } }
                else { NavigationLink(value: Destination.details(book)) { label } }
            }.buttonStyle(.plain).accessibilityIdentifier("row.\(book.id)")
            MoreButton(book: book)
        }.padding(.vertical, 7)
    }
    private var label: some View {
        HStack(spacing: 14) {
            Cover(book: book, width: 54)
            VStack(alignment: .leading, spacing: 3) {
                Text(book.title).font(.headline).lineLimit(2)
                Text(book.author).font(.subheadline).foregroundStyle(.secondary)
                Text(shelf.status(book)).font(.caption).foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }.contentShape(Rectangle()).multilineTextAlignment(.leading)
    }
}

extension Bookshelf {
    func status(_ book: Book) -> String {
        let read = state(book)
        if read.copyRemoved == true { return "Restore Reading Copy" }
        if read.completed != nil { return "Finished" }
        let description = isSample(book) ? "Sample" : book.kind.rawValue
        if read.fraction > 0 { return "\(description) • \(Int(read.fraction * 100))%" }
        return description
    }
}
