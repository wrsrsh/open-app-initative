import SwiftUI

struct LibraryItem: Identifiable {
    let volumes: [Book]
    var grouped: Bool { volumes.count > 1 }
    var first: Book { volumes[0] }
    var id: String { grouped ? "classics" : first.id }
    var title: String { grouped ? "Open Books Classics" : first.title }
    var author: String { grouped ? "Multiple Authors" : first.author }
    var members: Set<String> { Set(volumes.map(\.id)) }

    @MainActor static func items(_ books: [Book], in shelf: Bookshelf) -> [Self] {
        let classics = shelf.data.groupSeries == true
            ? books.filter { $0.kind == .ebook && $0.imported == nil && shelf.owns($0) } : []
        let grouped = Set(classics.map(\.id))
        var result = [Self]()
        for book in books {
            if !grouped.contains(book.id) { result.append(Self(volumes: [book])) }
            else if book.id == classics.first?.id { result.append(Self(volumes: classics)) }
        }
        switch shelf.data.sort {
        case .author: result.sort { $0.author.localizedStandardCompare($1.author) == .orderedAscending }
        case .title: result.sort { $0.title.localizedStandardCompare($1.title) == .orderedAscending }
        default: break
        }
        return result
    }
}

struct LibraryJacket: View {
    @Environment(Bookshelf.self) private var shelf
    let item: LibraryItem
    let selecting: Bool
    let active: Bool
    let toggle: () -> Void

    var body: some View {
        VStack(spacing: 8) {
            action
                .buttonStyle(.plain)
                .accessibilityLabel(item.grouped ? "\(item.title), \(item.volumes.count) books" : item.first.credit)
                .accessibilityIdentifier("library.\(item.id)")
                .accessibilityAddTraits(active ? .isSelected : [])
            if !selecting {
                HStack(spacing: 4) {
                    if item.grouped {
                        Text("\(item.volumes.count) books").font(.footnote)
                    } else {
                        LibraryReadingStatus(book: item.first)
                    }
                    Spacer(minLength: 0)
                    if !item.grouped { MoreButton(book: item.first) }
                }
                .padding(.leading, 4).foregroundStyle(.secondary).frame(height: 28)
            }
        }.padding(.horizontal, 3)
    }

    @ViewBuilder private var action: some View {
        if selecting {
            Button(action: toggle) {
                cover.opacity(active ? 1 : 0.48)
                    .overlay(alignment: .bottomTrailing) {
                        Image(systemName: active ? "checkmark.circle.fill" : "circle")
                            .symbolRenderingMode(.palette).foregroundStyle(.white, .black)
                            .font(.system(size: 23, weight: .medium))
                            .background(Color.black.opacity(0.10), in: Circle())
                            .padding(9)
                    }
            }
        } else if item.grouped {
            NavigationLink(value: Destination.list(item.title, item.volumes)) { cover }
        } else {
            Button { shelf.open(item.first) } label: { cover }
                .contextMenu { BookMenu(book: item.first) }
                .draggable(item.first.id)
                .dropDestination(for: String.self) { ids, _ in
                    guard let first = ids.first, first != item.id, shelf.data.library.contains(first),
                          shelf.owns(item.first) else { return false }
                    var order = shelf.data.library.filter { $0 != first }
                    order.insert(first, at: order.firstIndex(of: item.id) ?? order.endIndex)
                    shelf.data.library = order
                    shelf.data.sort = .manual
                    return true
                }
        }
    }

    private var cover: some View {
        GeometryReader { frame in
            LibraryCover(item: item, width: max(1, frame.size.width - 6))
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
        }.aspectRatio(1 / 1.54, contentMode: .fit).contentShape(Rectangle())
    }
}

struct LibraryCover: View {
    let item: LibraryItem
    let width: CGFloat
    var body: some View {
        if item.grouped {
            ZStack(alignment: .bottomTrailing) {
                ForEach(Array(item.volumes.prefix(3).enumerated().reversed()), id: \.element.id) { index, book in
                    Cover(book: book, width: width * 0.85, classics: true)
                        .offset(x: -CGFloat(index) * width * 0.074, y: -CGFloat(index) * width * 0.094)
                }
            }.frame(width: width, height: width * 1.52, alignment: .bottomTrailing)
        } else {
            Cover(book: item.first, width: width)
        }
    }
}

struct LibraryReadingStatus: View {
    @Environment(Bookshelf.self) private var shelf
    let book: Book

    @ViewBuilder var body: some View {
        if shelf.isSample(book) {
            let reading = shelf.state(book)
            if reading.position != nil && reading.completed == nil {
                Button { shelf.acquire(book) } label: {
                    Text("GET").font(.caption2.bold()).padding(.horizontal, 9).padding(.vertical, 3)
                        .overlay(Capsule().stroke(.primary, lineWidth: 1))
                        .frame(minWidth: 44, minHeight: 36).contentShape(Rectangle())
                }.buttonStyle(.plain).accessibilityLabel("Get \(book.title)")
                    .accessibilityIdentifier("library.get.\(book.id)")
            } else {
                Text("SAMPLE").font(.caption2.bold()).padding(.horizontal, 6).padding(.vertical, 2)
                    .foregroundStyle(.white).background(.red, in: Capsule())
            }
        } else {
            if book.kind == .audio { Image(systemName: "headphones").font(.caption) }
            Text(shelf.status(book)).font(.footnote).lineLimit(1).minimumScaleFactor(0.76)
        }
    }
}

struct LibraryLine: View {
    @Environment(Bookshelf.self) private var shelf
    let item: LibraryItem
    let selecting: Bool
    let active: Bool
    let toggle: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Group {
                if selecting {
                    Button(action: toggle) {
                        HStack {
                            Image(systemName: active ? "checkmark.circle.fill" : "circle").font(.title2)
                            label.opacity(active ? 1 : 0.55)
                        }
                    }
                    .accessibilityAddTraits(active ? .isSelected : [])
                } else if item.grouped {
                    NavigationLink(value: Destination.list(item.title, item.volumes)) { label }
                } else {
                    Button { shelf.open(item.first) } label: { label }
                }
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("row.\(item.id)")
            if !selecting && !item.grouped { MoreButton(book: item.first) }
        }.padding(.vertical, 9)
    }

    private var label: some View {
        HStack(spacing: 12) {
            LibraryCover(item: item, width: 48)
            VStack(alignment: .leading, spacing: 4) {
                Text(item.title).font(.subheadline.bold()).lineLimit(2)
                Text(item.author).font(.caption).foregroundStyle(.secondary)
                if item.grouped {
                    Text("\(item.volumes.count) books").font(.caption).foregroundStyle(.secondary)
                } else if shelf.isSample(item.first) {
                    Text("SAMPLE").font(.caption2.bold()).padding(.horizontal, 6).padding(.vertical, 2)
                        .foregroundStyle(.white).background(.red, in: Capsule())
                } else {
                    Text(shelf.status(item.first)).font(.caption).foregroundStyle(.secondary)
                }
            }
            Spacer(minLength: 0)
        }
        .multilineTextAlignment(.leading).contentShape(Rectangle())
    }
}

struct DownloadPolicyMenu: View {
    @Environment(Bookshelf.self) private var shelf
    var body: some View {
        Menu {
            Picker("Remove Downloads", selection: Binding(
                get: { shelf.data.removeFinishedDownloads == true },
                set: { shelf.data.removeFinishedDownloads = $0 }
            )) {
                Text("Automatically When Finished").tag(true)
                Text("Manually").tag(false)
            }.pickerStyle(.inline)
        } label: {
            Label("Remove Downloads…", systemImage: "trash")
        }
        .accessibilityIdentifier("library.cleanup")
    }
}
