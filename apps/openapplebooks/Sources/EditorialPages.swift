import SwiftUI

struct FeaturePage: View {
    @Environment(Bookshelf.self) private var shelf
    @Environment(\.horizontalSizeClass) private var widthClass
    let feature: Feature

    private var month: String { Date.now.formatted(.dateTime.month(.wide)) }
    private var heading: String {
        switch feature {
        case .staff: widthClass == .compact ? "Staff Picks\nBooks for\n\(month)" : "Staff Picks for \(month)"
        case .firsts: "Staff Picks\nFirst Novels"
        case .listen: "Books you’ve\nalways meant\nto read"
        default: feature.rawValue
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                magazineCover
                VStack(alignment: .leading, spacing: 10) {
                    Text(heading)
                        .font(.system(.largeTitle, design: .serif, weight: .bold))
                        .accessibilityAddTraits(.isHeader)
                        .accessibilityIdentifier("editorial.heading")
                    Text(feature.introduction).font(.body).lineSpacing(1)
                        .accessibilityIdentifier("editorial.introduction")
                }.padding(.horizontal, 32).padding(.top, 22).padding(.bottom, 16)
                switch feature {
                case .month: monthlyIssue
                case .staff: staffIssue
                case .firsts: debuts
                case .club: club
                case .listen: grid(feature.books)
                }
            }.padding(.bottom, 40)
        }.ignoresSafeArea(.container, edges: .top)
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(.hidden, for: .navigationBar)
        .toolbar {
            if feature == .club, let first = feature.books.first {
                ToolbarItem(placement: .topBarTrailing) {
                    let saved = shelf.data.want.contains(first.id)
                    Button(saved ? "Remove from Want to Read" : "Want to Read",
                           systemImage: saved ? "bookmark.fill" : "bookmark") {
                        shelf.toggleWant(first)
                    }.accessibilityIdentifier("club.save")
                        .accessibilityLabel(saved ? "Remove from Want to Read" : "Want to Read")
                        .accessibilityAddTraits(saved ? .isSelected : [])
                }
            }
            ToolbarItem(placement: .topBarTrailing) {
                ShareLink(item: heading + "\n\n" + feature.introduction + "\n\n" +
                          feature.books.map(\.credit).joined(separator: "\n"))
                    .accessibilityIdentifier("editorial.share")
            }
        }
    }

    @ViewBuilder private var magazineCover: some View {
        switch feature {
        case .month:
            ZStack(alignment: .bottomLeading) {
                feature.ink
                Rectangle().fill(Color(rgb: 0x4465A0)).frame(height: 165)
                    .rotationEffect(.degrees(-22)).scaleEffect(1.35).offset(y: 87)
                Text("New in\n\(month)").font(.system(size: 57, weight: .heavy, design: .rounded))
                    .tracking(-2).lineSpacing(-7).foregroundStyle(Color(rgb: 0xFECFDF))
                    .shadow(color: Color(rgb: 0x294878), radius: 0, x: 4, y: 2)
                    .minimumScaleFactor(0.65).lineLimit(2).padding(25)
            }.frame(maxWidth: .infinity).frame(height: 232).clipped().accessibilityHidden(true)
        case .club:
            Color(rgb: 0xF5EBD5)
                .overlay {
                    if let image = AustenJacket.portrait {
                        Image(uiImage: image).resizable().scaledToFit().saturation(0.2)
                            .padding(.top, 42).blendMode(.multiply)
                    }
                }
                .overlay(alignment: .bottom) {
                    LinearGradient(colors: [.clear, Color(.systemBackground)],
                                   startPoint: .top, endPoint: .bottom).frame(height: 54)
                }
                .frame(height: 321).accessibilityHidden(true)
        default:
            FeatureArt(feature: feature).frame(height: feature == .listen ? 240 : 238)
        }
    }

    @ViewBuilder private var monthlyIssue: some View {
        monthlyShelf("Staff Picks", heading: "Staff Picks for \(month)", books: Feature.staff.books,
                     destination: .feature(.staff))
        let mysteries = shelf.visibleBooks(["styles", "holmes", "dorian", "dracula"])
        monthlyShelf("Mysteries & Thrillers", heading: "Mysteries & Thrillers", books: mysteries,
                     destination: .grid("Mysteries & Thrillers", mysteries))
        if shelf.data.displayAudio { CoverShelf(title: "Listen This Month", books: shelf.audio, destination: .feature(.listen)) }
        Text("New to the Rotation").bookHeading().padding(.horizontal, 28).padding(.vertical, 24)
        grid(feature.books)
    }

    @ViewBuilder private func monthlyShelf(_ title: String, heading: String, books: [Book],
                                           destination: Destination) -> some View {
        let visible = books.filter { shelf.state($0).hidden != true }
        if !visible.isEmpty {
            Divider().padding(.horizontal, 30)
            NavigationLink(value: destination) {
                HStack(spacing: 4) {
                    Text(heading).font(.system(.headline, design: .serif, weight: .bold))
                    Image(systemName: "chevron.right").font(.caption.bold()).foregroundStyle(.tertiary)
                }
                .contentShape(Rectangle())
                .frame(minHeight: 44)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("shelf." + title)
            .accessibilityAddTraits(.isHeader)
            .padding(.horizontal, 30).padding(.top, 8)
            ScrollView(.horizontal) {
                HStack(alignment: .top, spacing: 16) {
                    ForEach(visible) { book in
                        EditionTile(book: book, namespace: "month." + title).frame(width: 156)
                    }
                }.scrollTargetLayout().padding(.top, 9).padding(.bottom, 17)
            }
            .contentMargins(.horizontal, 30, for: .scrollContent)
            .scrollIndicators(.hidden)
            .scrollTargetBehavior(.viewAligned)
        }
    }

    @ViewBuilder private var staffIssue: some View {
        NavigationLink(value: Destination.feature(.firsts)) {
            HStack(spacing: 5) {
                Text("Discover this month’s first novels").font(.body)
                Image(systemName: "chevron.right").font(.caption.bold()).foregroundStyle(.tertiary)
            }
            .multilineTextAlignment(.leading)
            .frame(minHeight: 44).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 32).padding(.bottom, 7)
        .accessibilityIdentifier("staff.firsts")
        grid(feature.books)
        if let book = feature.books.first {
            Text("The Editors’ Choice").bookHeading().padding(.top, 30).padding(.horizontal, 28)
            CatalogRow(book: book).padding(.horizontal, 28)
            readingNote("Try drawing a floor plan of Styles Court. Mark where each person last saw the others, then look again after Poirot walks through the house. The rooms tell a very different story the second time.", id: "staff.note")
        }
    }

    @ViewBuilder private var debuts: some View {
        let visible = feature.books.filter { shelf.state($0).hidden != true }
        if visible.isEmpty {
            ContentUnavailableView("No Visible Titles", systemImage: "books.vertical")
        }
        ForEach(visible) { book in
            DebutSelection(book: book, guide: book.id == "frankenstein"
                ? "Notice how long Mary Shelley makes us wait to hear the creature’s version of events. A captain writes home to his sister about ice, dogs and a man on a sledge. Then he lends the page to a stranger. We hear from a son, a student, a friend. Everyone seems to have a story to tell about the creature, and by the time he finally speaks, you may have made up your mind about him. For a second reading, try starting with his own account of learning to read. Go back to those first letters afterward. Does the man you meet on the ice sound the same?"
                : "Hastings likes to think he has a good eye for detail. A useful way to read this first case is to keep two lists as you go. On one side, put the things he sees. On the other, write down what he decides those things mean. Compare your lists when Poirot arrives. Christie has given us a wonderfully companionable guide through Styles Court, and she knows exactly how much we want to trust him.")
        }
    }

    @ViewBuilder private var club: some View {
        if let first = feature.books.first {
            VStack(alignment: .leading, spacing: 5) {
                Text("THIS MONTH’S PICK").font(.caption.bold()).foregroundStyle(.secondary)
                CatalogRow(book: first)
            }.padding(.horizontal, 28).padding(.top, 18)
            readingNote("Does Elizabeth value wit because it helps her see clearly, or because a clever answer can keep an uncomfortable question at bay?", id: "club.prompt")
        }
        Text("More to Explore").bookHeading().padding(.horizontal, 28).padding(.top, 26)
            .accessibilityIdentifier("club.explore")
        ScrollView(.horizontal) {
            HStack(spacing: 14) {
                if let first = feature.books.first { clubCard("Read the Pick", first) }
                if shelf.data.displayAudio, let audio = shelf.audio.first(where: { $0.id == "prideAudio" }) {
                    clubCard("Listen to the Pick", audio)
                }
            }.scrollTargetLayout().padding(.vertical, 18)
        }.contentMargins(.horizontal, 28, for: .scrollContent).scrollTargetBehavior(.viewAligned).scrollIndicators(.hidden)
        if shelf.data.displayAudio {
            CoverShelf(title: "Listen to Previous Picks", books: shelf.visibleBooks(["magi", "cat", "heart"]), jacketWidth: 164)
        }
        Text("From the Reading Group").bookHeading().padding(.horizontal, 28).padding(.top, 24)
            .accessibilityIdentifier("club.group")
        NavigationLink(value: Destination.feature(.firsts)) {
            HStack {
                Text("Two first novels to discuss next").font(.system(.title2, design: .serif, weight: .bold))
                    .multilineTextAlignment(.leading).padding(22)
                Spacer()
                if let book = Feature.firsts.books.first {
                    Cover(book: book, width: 94).rotationEffect(.degrees(10)).offset(x: 5, y: 15)
                }
            }.foregroundStyle(.black).background(feature.ink).clipShape(.rect(cornerRadius: 14))
        }.buttonStyle(.plain).padding(.horizontal, 28).padding(.top, 16).accessibilityIdentifier("club.next")
        CoverShelf(title: "Read All the Picks", books: feature.books, jacketWidth: 142)
    }

    private func clubCard(_ title: String, _ book: Book) -> some View {
        NavigationLink(value: Destination.details(book)) {
            HStack {
                Text(title).font(.title3.bold()).multilineTextAlignment(.leading).padding(.leading, 20)
                Spacer()
                Cover(book: book, width: 92).padding(.trailing, 16)
            }
            .frame(width: 275, height: 156)
            .background(feature.ink).foregroundStyle(.black).clipShape(.rect(cornerRadius: 16))
            .shadow(color: .black.opacity(0.13), radius: 7, y: 3)
        }.buttonStyle(.plain).accessibilityIdentifier("club.pick.\(book.id)")
    }

    private func readingNote(_ text: String, id: String) -> some View {
        VStack(alignment: .leading, spacing: 11) {
            Image(systemName: "quote.opening").font(.title).foregroundStyle(.tertiary).accessibilityHidden(true)
            Text(text).font(.system(.title3, design: .serif)).lineSpacing(4)
                .accessibilityIdentifier(id)
            Text("DISCUSSION GUIDE").font(.caption2.bold()).tracking(1).foregroundStyle(.secondary)
        }
        .padding(21).background(Color(.secondarySystemBackground), in: .rect(cornerRadius: 15))
        .padding(.horizontal, 28).padding(.bottom, 14)
    }

    private func grid(_ books: [Book]) -> some View {
        EditionGrid(books: books.filter { shelf.state($0).hidden != true })
    }
}
