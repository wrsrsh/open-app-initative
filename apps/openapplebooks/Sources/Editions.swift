import SwiftUI

extension Book {
    var accompanyingEdition: Book? {
        guard imported == nil else { return nil }
        return Book.catalog.first { $0.kind != kind && $0.title == title && $0.author == author }
    }

    var availabilityText: String {
        var parts = [String]()
        if let year { parts.append(String(year)) }
        switch id {
        case "prideAudio": parts.append("11 hr 10 min")
        case "magi": parts.append("13 min")
        case "heart": parts.append("18 min")
        case "cat": parts.append("27 min")
        default: parts.append(poemLength ?? publisher)
        }
        return parts.joined(separator: "  •  ")
    }

    var fileSize: String? {
        guard let url, let size = try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize else { return nil }
        return ByteCountFormatter.string(fromByteCount: Int64(size), countStyle: .file)
    }
}

struct BookDetail: View {
    @Environment(Bookshelf.self) private var shelf
    @Environment(\.dismiss) private var dismiss
    let book: Book
    var classics = false
    @State private var publisher = false
    @State private var information = false
    @State private var terms = false
    @State private var compactTitle = false
    @State private var acquiring = false
    @State private var builder = EditionBuilder()
    private var removed: Bool { shelf.owns(book) && shelf.state(book).copyRemoved == true }
    private var audio: Bool { book.kind == .audio }
    private var saved: Bool { shelf.data.want.contains(book.id) }
    private var rating: Int { shelf.state(book).rating }
    private var paper: Color {
        if book.id == "pride" { return Color(rgb: classics ? 0x337E61 : 0xA74A2B) }
        if classics && book.id == "frankenstein" { return Color(rgb: 0x625F60) }
        if book.id == "prideAudio" { return Color(rgb: 0x368967) }
        return book.tint
    }

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {
                hero
                if book.id == "prideAudio" { ListenersNote() }
                publisherPreview
                reviews
                if let linked = book.accompanyingEdition, audio || (!classics && shelf.owns(linked)),
                   shelf.state(linked).hidden != true {
                    companion(linked)
                        .foregroundStyle(.white).buttonStyle(.plain)
                        .background(paper, in: .rect(cornerRadius: 20))
                        .padding(.horizontal, 32).padding(.bottom, 20)
                }
                if book.imported == nil { RelatedEditions(book: book) }
                VStack(alignment: .leading, spacing: 14) {
                    Button { information = true } label: {
                        HStack { Text("Edition Details").bookHeading(); Image(systemName: "chevron.right").font(.caption.bold()) }
                    }.accessibilityIdentifier("books.editionDetails")
                    LabeledContent("Format", value: book.kind.rawValue)
                    LabeledContent("Genre", value: book.genre)
                    LabeledContent("Publisher", value: book.publisher)
                    if let size = book.fileSize { LabeledContent(book.id == "prideAudio" ? "First track" : "Size", value: size) }
                }.font(.subheadline).padding(32)
                if book.imported == nil {
                    ReadingRequirements(book: book)
                    Button { terms = true } label: {
                        HStack(spacing: 4) {
                            Text("Terms & Conditions")
                            Image(systemName: "chevron.right").font(.caption2.bold())
                        }
                    }.font(.footnote).foregroundStyle(.secondary)
                        .padding(32).accessibilityIdentifier("books.editionTerms")
                }
            }
        }
        .ignoresSafeArea(.container, edges: .top)
        .onScrollGeometryChange(for: Bool.self) { geometry in
            geometry.contentOffset.y + geometry.contentInsets.top > (classics ? 414 : 360)
        } action: { _, compact in compactTitle = compact }
        .toolbarBackground(compactTitle ? .visible : .hidden, for: .navigationBar)
        .navigationBarBackButtonHidden()
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) { CloseButton() }
            ToolbarItem(placement: .principal) {
                if compactTitle {
                    VStack(spacing: 1) {
                        Text(book.title).font(.subheadline.bold()).lineLimit(1)
                        Text(book.author).font(.caption2).foregroundStyle(.secondary).lineLimit(1)
                    }.frame(maxWidth: 170)
                }
            }
            ToolbarItemGroup(placement: .topBarTrailing) {
                Button(saved ? "Remove from Want to Read" : "Want to Read", systemImage: saved ? "checkmark" : "plus") {
                    shelf.toggleWant(book)
                }
                .accessibilityIdentifier("books.want")
                .accessibilityLabel(saved ? "Remove from Want to Read" : "Want to Read")
                .accessibilityValue(saved ? "Added" : "Not added")
                Menu { BookMenu(book: book) } label: { Image(systemName: "ellipsis") }
                    .accessibilityLabel("More").accessibilityIdentifier("books.editionMenu")
            }
        }
        .onAppear { shelf.viewed(book) }
        .onChange(of: shelf.all) { _, items in
            if !items.contains(book) { dismiss() }
        }
        .sheet(isPresented: $information) { EditionInformation(book: book, classics: classics) }
        .sheet(isPresented: $acquiring, onDismiss: { builder.beginIfConfirmed() }) {
            AcquireEdition(book: book, restoring: removed, confirm: builder.confirm)
        }
        .task(id: builder.request) { await builder.prepare(book, in: shelf) }
        .sheet(isPresented: $publisher) { PublisherSheet(book: book, classics: classics) }
        .sheet(isPresented: $terms) { CatalogTerms() }
    }

    @ViewBuilder private var acquisition: some View {
        if builder.building {
            ReadingCopyProgress(tracker: builder.tracker, stop: builder.stop)
        } else if builder.request != nil {
            ProgressView().tint(.black).frame(maxWidth: .infinity, minHeight: 50)
                .background(.white, in: Capsule())
                .accessibilityLabel("Checking edition")
                .accessibilityIdentifier("acquire.checking")
        } else {
            Button {
                if removed || (!shelf.owns(book) && book.kind == .ebook && book.imported == nil) { acquiring = true }
                else if shelf.owns(book) { shelf.open(book) }
                else { shelf.acquire(book) }
            } label: {
                HStack(spacing: 7) {
                    if removed { Image(systemName: "arrow.down.circle").accessibilityHidden(true) }
                    Text(removed ? "Restore" : shelf.owns(book) ? book.button : "Get")
                }.foregroundStyle(.black).frame(maxWidth: .infinity, minHeight: 50)
            }
            .background(.white, in: Capsule())
            .accessibilityIdentifier("books.get")
        }
    }

    private var hero: some View {
        VStack(spacing: 0) {
            Cover(book: book, width: audio ? 246 : classics ? 193 : 185, classics: classics, describedAs: "books.heroCover")
                .padding(.top, audio ? 114 : classics ? 133 : 71)
                .padding(.bottom, 28)
            if book.imported == nil {
                NavigationLink(value: Destination.series(audio)) {
                    HStack(spacing: 3) {
                        Text("OPEN BOOKS CLASSICS").font(.caption.bold()).tracking(1.1)
                        Image(systemName: "chevron.right").font(.caption2.bold())
                    }
                    .padding(.bottom, 4)
                    .overlay(alignment: .bottom) { Rectangle().frame(height: 1).opacity(0.82) }
                }.buttonStyle(.plain).padding(.bottom, 15).accessibilityIdentifier("books.series")
            }
            Text(book.title).font(.system(.title2, design: .serif, weight: .bold)).multilineTextAlignment(.center)
            NavigationLink(value: Destination.author(book.author)) {
                HStack(spacing: 5) {
                    Text(book.author).font(.body)
                    Image(systemName: "chevron.right").font(.caption.bold()).opacity(0.6)
                }.padding(.vertical, 7)
            }.buttonStyle(.plain).accessibilityIdentifier("books.author")
            NavigationLink(value: Destination.reviews(book)) {
                HStack(spacing: 5) {
                    Image(systemName: "star.fill").font(.caption)
                    Text(rating == 0 ? "Rate" : "\(rating) of 5")
                    Text("•")
                    Text(book.genre)
                }.font(.footnote.weight(.medium)).opacity(0.79).padding(.vertical, 8)
            }.buttonStyle(.plain)
            VStack(alignment: .leading, spacing: 4) {
                Button { information = true } label: {
                    HStack(spacing: 5) {
                        Text(book.kind.rawValue).font(.headline)
                        Image(systemName: "info.circle").font(.footnote.bold())
                    }.padding(.trailing, 25).contentShape(Rectangle())
                }.accessibilityIdentifier("books.editionInfo")
                if let narrator = book.narrator { Text("Narrated by \(narrator)").font(.footnote).opacity(0.9) }
                Text(book.availabilityText).font(.footnote).opacity(0.88)
                HStack(spacing: 8) {
                    if !shelf.owns(book) && !builder.building {
                        Button { shelf.open(book, sample: true) } label: {
                            HStack(spacing: 4) {
                                Image(systemName: audio ? "headphones" : "doc.plaintext.fill").font(.subheadline)
                                Text(audio ? "Preview" : "Sample")
                            }.frame(maxWidth: .infinity, minHeight: 50)
                        }
                        .background(.white.opacity(0.18), in: Capsule())
                        .accessibilityIdentifier("books.sample")
                    }
                    acquisition
                }.font(.headline).padding(.top, 9).shadow(color: .black.opacity(0.09), radius: 5, y: 3)
            }
            .padding(16).background(.white.opacity(0.14), in: .rect(cornerRadius: 20))
            .padding(.top, 12)
            if !audio, let linked = book.accompanyingEdition, classics || !shelf.owns(linked),
               shelf.state(linked).hidden != true {
                companion(linked)
            }
        }
        .buttonStyle(.plain).foregroundStyle(.white)
        .padding(.horizontal, 32).padding(.bottom, 32)
        .frame(maxWidth: .infinity)
        .background {
            LinearGradient(colors: [paper, paper, .black.opacity(0.24)], startPoint: .top, endPoint: .bottom)
                .background(paper).padding(.top, -420)
        }
    }

    private func companion(_ linked: Book) -> some View {
        let owned = shelf.owns(linked)
        let action = owned ? linked.button : "Get"
        return HStack(alignment: .center, spacing: 10) {
            NavigationLink(value: Destination.details(linked)) {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 4) {
                        Text(linked.kind == .audio ? "View the Audiobook" : "View the Book").font(.headline)
                        Image(systemName: "chevron.right").font(.caption2.bold()).opacity(0.72)
                    }
                    HStack(spacing: 8) {
                        Cover(book: linked, width: 34)
                        VStack(alignment: .leading) {
                            Text(linked.narrator == nil ? "Written by" : "Narrated by").opacity(0.82)
                            Text(linked.narrator ?? linked.author).bold()
                        }.font(.caption)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
            }
            .accessibilityIdentifier("books.companion")
            Button {
                if owned { shelf.open(linked) }
                else { shelf.acquire(linked) }
            } label: {
                Text(action).font(.subheadline.bold())
                    .frame(minWidth: 78, minHeight: 34)
                    .background(.white.opacity(0.16), in: Capsule())
                    .frame(minHeight: 44).contentShape(Rectangle())
            }
            .accessibilityLabel("\(action) \(linked.kind.rawValue)")
            .accessibilityIdentifier("books.companionAction")
        }
        .padding(16).background(.white.opacity(0.14), in: .rect(cornerRadius: 20)).padding(.top, 8)
    }

    private var publisherPreview: some View {
        Button { publisher = true } label: {
            VStack(alignment: .leading, spacing: 8) {
                Text("From the Publisher").font(.system(.headline, design: .serif, weight: .bold))
                Text(book.summary).font(.subheadline).foregroundStyle(.secondary)
                    .lineSpacing(3).lineLimit(4).truncationMode(.tail).multilineTextAlignment(.leading)
                Text("More").font(.subheadline.weight(.semibold))
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }.buttonStyle(.plain).accessibilityIdentifier("books.publisher")
            .padding(.horizontal, 32).padding(.top, 27)
    }

    private var reviews: some View {
        VStack(alignment: .leading, spacing: 14) {
            sectionLink("Ratings & Reviews", .reviews(book)).accessibilityIdentifier("books.reviews")
            StarRating(book: book)
            if let review = shelf.state(book).review {
                ReviewCard(review: review, rating: rating, author: "You")
            } else {
                Button("Write a Review", systemImage: "square.and.pencil") { shelf.reviewing = book }
                    .font(.subheadline)
            }
        }.padding(.horizontal, 32).padding(.vertical, 27)
    }
}

struct PublisherSheet: View {
    let book: Book
    let classics: Bool
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 29) {
                    Text("From the Publisher").font(.system(.title2, design: .serif, weight: .bold))
                    Capsule().fill(.tertiary).frame(width: 48, height: 4)
                    Text(book.summary).font(.body).foregroundStyle(.secondary)
                        .lineSpacing(5).frame(maxWidth: .infinity, alignment: .leading)
                        .accessibilityIdentifier("books.publisherText")
                    HStack(spacing: 13) {
                        Cover(book: book, width: 40, classics: classics, describedAs: "books.publisherCover")
                        VStack(alignment: .leading, spacing: 3) {
                            Text(book.title).font(.subheadline.bold())
                            Text(book.publisher).font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                    }.padding(.vertical, 18).overlay(alignment: .top) { Divider() }
                        .accessibilityElement(children: .combine).accessibilityIdentifier("books.publisherCredit")
                }.padding(.horizontal, 26).padding(.vertical, 23)
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarTrailing) { CloseButton() } }
        }
    }
}

struct EditionInformation: View {
    let book: Book
    let classics: Bool
    @State private var expanded = false
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 19) {
                    HStack(spacing: 14) {
                        Cover(book: book, width: 36, classics: classics, describedAs: "books.informationCover")
                        VStack(alignment: .leading) {
                            Text("Edition Details").font(.title3.bold())
                            Text(book.kind.rawValue).font(.subheadline).foregroundStyle(.secondary)
                        }
                        Spacer()
                        CloseButton().frame(width: 44, height: 44).glassEffect()
                    }
                    Divider()
                    Text("Publisher Description").font(.subheadline.bold())
                    Text(book.summary).font(.subheadline).foregroundStyle(.secondary).lineSpacing(3).lineLimit(expanded ? nil : 4)
                    Button(expanded ? "Show Less" : "More") { expanded.toggle() }.font(.subheadline.bold())
                    Divider()
                    if let year = book.year { info("First published", String(year), "calendar") }
                    if book.imported == nil { info("Language", "English", "globe") }
                    if let narrator = book.narrator { info("Narrator", narrator, "person.wave.2") }
                    if let size = book.fileSize { info(book.id == "prideAudio" ? "First track size" : "Size", size, "folder") }
                    info("Publisher", book.publisher, "building")
                    Divider()
                    if book.kind == .ebook {
                        NavigationLink {
                            VStack(alignment: .leading, spacing: 28) {
                                info("Adjustable Layout", "Choose a text size, font and weight. You can also adjust line, word and character spacing and page margins.", "text.line.first.and.arrowtriangle.forward")
                                info("Contrast", "Use dark or light appearance with one of the six reading themes.", "circle.lefthalf.filled")
                                info("Line Guide", "Follow a passage with a movable reading band and adjust the surrounding dimming.", "line.3.horizontal")
                                Spacer()
                            }.padding(24).navigationTitle("Accessibility")
                        } label: {
                            HStack { Text("Accessibility").font(.headline); Image(systemName: "chevron.right").font(.footnote.bold()) }
                        }.accessibilityIdentifier("books.editionAccessibility")
                        Text("The reader provides adjustable type, contrast and a line guide for this edition.").font(.subheadline)
                    }
                }.frame(maxWidth: .infinity, alignment: .leading).padding(20)
            }.toolbar(.hidden, for: .navigationBar)
        }
    }

    private func info(_ label: String, _ value: String, _ icon: String) -> some View {
        HStack(alignment: .top, spacing: 13) {
            Image(systemName: icon).font(.title3).frame(width: 24).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 1) {
                Text(label).foregroundStyle(.secondary)
                Text(value).fontWeight(.medium)
            }.font(.subheadline)
        }.accessibilityElement(children: .combine)
    }
}
