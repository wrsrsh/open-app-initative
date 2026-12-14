import SwiftUI
import MapKit
import LocalAuthentication

enum CollectionRoute: Hashable {
    case folder(Folder)
    case album(String)
    case group(title: String, ids: [String])
    case albums, pinned, map, sharing, activity, wallpapers
}

struct CollectionDestination: View {
    let route: CollectionRoute
    var body: some View {
        switch route {
        case .folder(.map), .map: PlacesView()
        case .folder(let folder) where folder.protected: PrivateFolder(folder: folder)
        case .albums, .folder(.albumList): AlbumsList()
        case .folder(let entry) where [.trips, .memories, .media].contains(entry): PinnedCategory(folder: entry)
        case .sharing: AlbumsList(.shared)
        case .activity: AlbumsList(.activity)
        case .pinned: PinnedGrid()
        case .wallpapers: WallpaperSuggestions()
        default: CollectionDetail(route: route)
        }
    }
}

struct CollectionsScreen: View {
    @Environment(Library.self) private var library
    @State private var actions = PhotoActions()
    @State private var profile = false
    @State private var order = false
    @State private var pins = false
    @State private var shared = false
    @Namespace private var namespace
    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 29) {
                    ForEach(library.state.shelves) { shelf in
                        if shelf == .wallpapers {
                            NavigationLink(value: CollectionRoute.wallpapers) {
                                HStack {
                                    Text(shelf.rawValue).font(.title2.bold())
                                    Spacer(minLength: 4)
                                    Image(systemName: "chevron.right").font(.footnote.bold())
                                        .foregroundStyle(Color.accentColor)
                                        .frame(width: 28, height: 28)
                                        .background(Color(uiColor: .systemGray6), in: .circle)
                                }
                                .frame(minHeight: 44).contentShape(Rectangle())
                            }
                            .padding(.horizontal, 26)
                            .buttonStyle(.plain)
                            .accessibilityIdentifier("collection.Wallpapers")
                        } else {
                            VStack(alignment: .leading, spacing: 8) {
                                title(shelf)
                                if !library.state.collapsed.contains(shelf) { contents(shelf) }
                            }
                        }
                    }
                    Button("Reorder") { order = true }
                        .font(.title3.weight(.medium)).padding(.horizontal, 26).frame(minHeight: 44)
                }
                .padding(.top, 11).padding(.bottom, 26)
            }
            .safeAreaInset(edge: .top, spacing: 0) {
                HStack(spacing: 12) {
                    Text("Collections").font(.largeTitle.bold()).lineLimit(1).minimumScaleFactor(0.7)
                        .accessibilityAddTraits(.isHeader)
                    Spacer(minLength: 4)
                    menu
                    CircleControl("Profile", "person.fill") { profile = true }
                        .accessibilityIdentifier("profile")
                }
                .padding(.horizontal, 20).padding(.vertical, 6)
                .frame(minHeight: 59)
                .background(.regularMaterial)
            }
            .scrollIndicators(.hidden)
            .toolbarVisibility(.hidden, for: .navigationBar)
            .navigationDestination(for: CollectionRoute.self) { CollectionDestination(route: $0) }
            .sheet(isPresented: $order) { ArrangeCollections() }
            .sheet(isPresented: $pins) { EditPins() }
            .sheet(isPresented: $shared) { SharedAlbumEditor() }
            .sheet(isPresented: $profile) { ProfileScreen() }
            .photoActions(actions, in: namespace)
        }
    }

    private var menu: some View {
        Menu {
            ControlGroup {
                layoutChoice("Standard", symbol: "rectangle.grid.1x2.fill", columns: 3)
                layoutChoice("Compact", symbol: "square.grid.3x3.fill", columns: 4)
                layoutChoice("Large", symbol: "square.grid.2x2.fill", columns: 2)
            }
            Section {
                Button("Show All") { withAnimation { _ = library.change { $0.collapsed = [] } } }
                Button("Collapse All") { withAnimation { _ = library.change { $0.collapsed = Set(Shelf.allCases) } } }
            }
            Section {
                Button("Reorder") { order = true }
                PhotoImportButton()
            }
        } label: {
            Image(systemName: "ellipsis").font(.system(size: 19, weight: .semibold))
                .frame(width: 44, height: 44).glassEffect(.regular.interactive(), in: .circle)
        }
        .buttonStyle(.plain).accessibilityLabel("Customize Collections").accessibilityIdentifier("collections.more")
    }

    private func layoutChoice(_ name: String, symbol: String, columns: Int) -> some View {
        let chosen = library.state.collectionColumns == columns
        return Button {
            library.change { $0.collectionColumns = columns }
        } label: {
            Label(name, systemImage: chosen ? "checkmark.circle.fill" : symbol)
        }
        .accessibilityLabel(name)
        .accessibilityIdentifier("layout." + name)
        .accessibilityAddTraits(chosen ? .isSelected : [])
    }

    private func destination(_ shelf: Shelf) -> CollectionRoute? {
        switch shelf {
        case .pinned: .pinned
        case .albums: .albums
        case .shared: .sharing
        case .trips: .folder(.trips)
        case .memories: .folder(.memories)
        case .media: .folder(.media)
        default: nil
        }
    }

    private func title(_ shelf: Shelf) -> some View {
        let collapsed = library.state.collapsed.contains(shelf)
        return HStack(spacing: 8) {
            if let route = destination(shelf) {
                NavigationLink(value: route) {
                    HStack(spacing: 5) {
                        Text(shelf.rawValue)
                        Image(systemName: "chevron.right").font(.system(size: 17, weight: .bold)).foregroundStyle(.secondary)
                    }
                }.buttonStyle(.plain).accessibilityIdentifier("collection."+shelf.rawValue)
            } else {
                Text(shelf.rawValue)
            }
            Spacer(minLength: 0)
            if shelf == .pinned && !collapsed {
                Button("Edit") { pins = true }.smallPill().accessibilityIdentifier("pins.edit")
            }
            if shelf == .albums && !collapsed && !library.albums.isEmpty {
                Button("Create") { actions.present(.create, for: []) }.smallPill().accessibilityIdentifier("album.create")
            }
            if shelf == .shared && !collapsed {
                NavigationLink(value:CollectionRoute.activity) { Text("Activity").font(.footnote.bold()) }
            }
            Button {
                withAnimation(.snappy) {
                    _ = library.change { state in
                        if collapsed { state.collapsed.remove(shelf) } else { state.collapsed.insert(shelf) }
                    }
                }
            } label: {
                Image(systemName: "chevron.down").font(.system(size: 13, weight: .bold))
                    .rotationEffect(.degrees(collapsed ? -90 : 0))
                    .frame(width: 28, height: 28).background(Color(uiColor: .systemGray6), in: .circle)
                    .contentShape(.interaction, Circle().inset(by: -6))
            }
            .accessibilityLabel("\(collapsed ? "Expand" : "Collapse") \(shelf.rawValue)")
        }
        .font(.title2.bold()).padding(.horizontal, 26)
    }

    @ViewBuilder private func contents(_ shelf: Shelf) -> some View {
        switch shelf {
        case .memories:
            if library.memories.isEmpty {
                hint("memories", "No Memories Available", "Save a slideshow from your photos and videos to see it here.")
            } else {
                strip {
                    ForEach(library.memories) { album in
                        Button { actions.present(.slideshow, for: library.items(album), memory: album) } label: {
                            Card(title: album.name, photo: library.items(album).last, icon: "play.fill")
                        }.buttonStyle(.plain).disabled(library.items(album).isEmpty)
                            .accessibilityIdentifier("memory.\(album.name)")
                    }
                }
            }
        case .pinned:
            if library.state.pins.isEmpty {
                Button("Edit Pinned Collections") { pins = true }.padding(.horizontal, 16)
            } else {
                strip { ForEach(visiblePins) { pin in PinnedLink(folder: pin) } }
            }
        case .albums:
            if library.albums.isEmpty {
                hint("rectangle.stack.fill", "No Albums Available", "Albums will appear here when they are added to the library.", create: true)
            } else {
                strip {
                    ForEach(library.albums) { album in
                        NavigationLink(value: CollectionRoute.album(album.id)) {
                            Card(title: album.name, photo: library.items(album).last, icon: nil)
                        }.buttonStyle(.plain)
                    }
                }
            }
        case .shared:
            if library.sharedAlbums.isEmpty {
                VStack(alignment: .leading, spacing: 3) {
                    HStack {
                        Image(systemName: "person.2.fill").font(.title2).foregroundStyle(.tertiary)
                        Spacer()
                        Button("Start Sharing") { shared = true }
                            .smallPill().accessibilityIdentifier("sharing.new")
                    }
                    Spacer(minLength: 18)
                    Text("Shared Albums").font(.subheadline.weight(.medium)).foregroundStyle(.secondary)
                    Text("Collect photos for friends and family, then share a copy with the people you choose.")
                        .font(.footnote).foregroundStyle(.secondary)
                }
                .padding(20).frame(maxWidth: .infinity, minHeight: 155, alignment: .leading)
                .background(Color(uiColor: .systemGray6), in: .rect(cornerRadius: 22))
                .padding(.horizontal, 26)
            } else {
                strip {
                    ForEach(library.sharedAlbums) {album in
                        NavigationLink(value:CollectionRoute.album(album.id)) {
                            Card(title:album.name,photo:library.items(album).last,icon:"person.2.fill")
                        }.buttonStyle(.plain)
                    }
                }
            }
        case .people:
            let people = library.items(.people)
            if people.isEmpty {
                hint("person.2", "No People or Pets", "Add the keywords person, pet, dog, or cat in Info to organize this collection.")
            } else {
                strip {
                    ForEach(["dog", "person", "cat", "pet"].filter { !tagged(people, with: $0).isEmpty }, id: \.self) { tag in
                        let tags = tagged(people, with: tag)
                        NavigationLink(value: CollectionRoute.group(title: tag.capitalized, ids: tags.map(\.id))) {
                            Card(title: tag.capitalized, photo: tags.last, icon: nil)
                        }.buttonStyle(.plain)
                    }
                }
            }
        case .days, .trips:
            let buckets = groups(trips: shelf == .trips)
            if buckets.isEmpty {
                hint(shelf == .trips ? "airplane" : "calendar", "No \(shelf.rawValue) Available",
                     shelf == .trips ? "Add a location in Info to group photos into trips." : "Import photos or videos to get started.")
            } else {
                strip {
                    ForEach(buckets, id: \.0) { name, group in
                        NavigationLink(value: CollectionRoute.group(title: name, ids: group.map(\.id))) {
                            Card(title: name, photo: group.last, icon: nil)
                        }.buttonStyle(.plain)
                    }
                }
            }
        case .featured:
            if let feature = library.items(.featured).last {
                NavigationLink(value: CollectionRoute.folder(.featured)) {
                    Thumbnail(item: feature, size: 1200).frame(height: 192).frame(maxWidth: .infinity)
                        .clipShape(.rect(cornerRadius: 22)).padding(.horizontal, 26)
                }.buttonStyle(.plain).accessibilityLabel("Featured Photos, \(feature.title)")
                    .accessibilityIdentifier("featured.cover")
            } else {
                hint("sparkles", "No Featured Photos", "Photos from your library will appear here.")
            }
        case .media:
            let types: [Folder] = [.videos, .portraits, .panorama, .screenshots]
            let present = types.filter { !library.items($0).isEmpty }
            folderList(present.isEmpty ? [.photos] : present)
        case .wallpapers:
            EmptyView()
        case .utilities:
            folderList([.favorites, .hidden, .trash, .saved, .viewed, .imports,
                        .map, .shared, .edited, .duplicate, .rated, .noAlbum]
                .filter { $0 != .hidden || library.state.showHidden })
        }
    }

    private var visiblePins: [Folder] { library.state.pins.filter { $0 != .hidden || library.state.showHidden } }

    private func tagged(_ rows: [Photo], with tag: String) -> [Photo] {
        rows.filter { item in
            if tag == "person" { return !item.tags.isDisjoint(with: ["person", "portrait", "people"]) }
            return item.tags.contains(tag)
        }
    }
    private func groups(trips: Bool) -> [(String, [Photo])] {
        if trips { return library.locationGroups }
        return Dictionary(grouping: library.visible) { item in
            item.format(.dateTime.month(.abbreviated).day().year())
        }.sorted { ($0.value.last?.captured ?? .distantPast) > ($1.value.last?.captured ?? .distantPast) }
    }
    private func strip<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        ScrollView(.horizontal) {
            LazyHStack(spacing: 8) {
                Group { content() }
                    .containerRelativeFrame(.horizontal, count: library.state.collectionColumns, spacing: 8)
                    .aspectRatio(1, contentMode: .fit)
            }
            .scrollTargetLayout()
        }
        .contentMargins(.horizontal, 26, for: .scrollContent)
        .scrollTargetBehavior(.viewAligned)
        .scrollIndicators(.hidden)
        .scrollClipDisabled()
    }
    private func hint(_ symbol: String, _ title: String, _ body: String, create: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack {
                Image(systemName: symbol).font(.title2).foregroundStyle(.tertiary)
                Spacer()
                if create { Button("Create") { actions.present(.create, for: []) }.smallPill().accessibilityIdentifier("album.create") }
            }
            Spacer(minLength: 16)
            Text(title).font(.subheadline.weight(.medium))
            Text(body).font(.footnote)
        }
        .foregroundStyle(.secondary)
        .padding(20).frame(maxWidth: .infinity, minHeight: create ? 160 : 155, alignment: .leading)
        .background(Color(uiColor: .systemGray6), in: .rect(cornerRadius: 22))
        .padding(.horizontal, 26)
    }
    // Keep private folders in the first visible column, even in a full library.
    // Protected counts remain hidden until the collection is unlocked.
    private func folderList(_ folders: [Folder]) -> some View {
        let count = 3
        let columns = stride(from: 0, to: folders.count, by: count).map { index in
            Array(folders[index..<min(index + count, folders.count)])
        }
        return ScrollView(.horizontal) {
            HStack(alignment: .top, spacing: 9) {
                ForEach(columns.indices, id: \.self) { column in
                    VStack(spacing: 6) {
                        ForEach(columns[column]) { folder in
                            folderLink(folder)
                        }
                    }
                    .containerRelativeFrame(.horizontal, count: 7, span: 4, spacing: 9)
                }
            }
            .scrollTargetLayout()
        }
        .contentMargins(.horizontal, 26, for: .scrollContent)
        .scrollTargetBehavior(.viewAligned)
        .scrollIndicators(.hidden)
    }

    private func folderLink(_ folder: Folder) -> some View {
        let locked = folder.protected && library.state.lockCollections
        return NavigationLink(value: CollectionRoute.folder(folder)) {
            HStack(spacing: 8) {
                Image(systemName: folder.symbol)
                    .font(.body).foregroundStyle(.secondary).frame(width: 22)
                Text(folder.rawValue).font(.subheadline.weight(.medium))
                    .lineLimit(1).minimumScaleFactor(0.8)
                Spacer(minLength: 0)
                if locked { Image(systemName: "lock.fill").font(.caption).foregroundStyle(.secondary) }
            }
            .padding(.horizontal, 11)
            .frame(maxWidth: .infinity, minHeight: 44)
            .background(Color(uiColor: .systemGray6), in: .rect(cornerRadius: 11))
            .contentShape(.rect(cornerRadius: 11))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(folder.rawValue)
        .accessibilityValue(locked ? "Locked" : "\(library.items(folder).count) items")
        .accessibilityIdentifier("folder.\(folder.rawValue)")
    }
}

extension View {
    func smallPill() -> some View {
        self.font(.footnote.weight(.semibold)).padding(.horizontal, 12).frame(minHeight: 28)
            .foregroundStyle(Color.accentColor)
            .background(Color(uiColor: .tertiarySystemFill), in: .capsule)
            .contentShape(.interaction, Capsule().inset(by: -6))
    }
}

struct Card: View {
    let title: String
    let photo: Photo?
    let icon: String?
    var map = false
    var body: some View {
        Color.clear.aspectRatio(1, contentMode: .fit)
            .overlay {
                if map {
                    Map(initialPosition: .region(MKCoordinateRegion(
                        center: .init(latitude: 37.20, longitude: -121.99),
                        span: .init(latitudeDelta: 0.7, longitudeDelta: 0.75)
                    )), interactionModes: [])
                        .mapStyle(.standard(elevation: .flat, pointsOfInterest: .excludingAll, showsTraffic: false))
                        .allowsHitTesting(false)
                } else if let photo {
                    Thumbnail(item: photo)
                } else {
                    Color(uiColor: .systemGray5)
                    Image(systemName: icon ?? "photo").font(.title).foregroundStyle(.secondary)
                }
            }
            .overlay {
                LinearGradient(colors: [.clear, .black.opacity(0.06), .black.opacity(0.54)], startPoint: .top, endPoint: .bottom)
            }
            .overlay(alignment: .topTrailing) {
                if let icon, photo != nil {
                    Image(systemName: icon).font(.body.bold()).foregroundStyle(.white).padding(10)
                }
            }
            .overlay(alignment: .bottomLeading) {
                Text(title).font(.footnote.weight(.medium)).lineLimit(2).multilineTextAlignment(.leading)
                    .foregroundStyle(.white).padding(.horizontal, 10).padding(.vertical, 9)
            }
            .clipShape(.rect(cornerRadius: 16))
            .shadow(color: .black.opacity(0.10), radius: 14, y: 8)
            .accessibilityElement(children: .ignore).accessibilityLabel(title)
    }
}

private struct PinnedLink: View {
    @Environment(Library.self) private var library
    let folder: Folder
    var body: some View {
        NavigationLink(value: CollectionRoute.folder(folder)) {
            let image = folder.protected ? nil : folder == .saved ? library.items(.videos).last ?? library.items(folder).last : library.items(folder).last
            let icon: String? = folder.protected ? "lock.fill" : folder == .favorites ? "heart.fill" : image == nil ? folder.symbol : nil
            Card(title: folder.rawValue, photo: image, icon: icon, map: folder == .map)
        }
        .buttonStyle(.plain).accessibilityIdentifier("pin.\(folder.rawValue)")
    }
}

private struct PinnedGrid: View {
    @Environment(Library.self) private var library
    @State private var edit = false
    var body: some View {
        ScrollView {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 3), spacing: 8) {
                ForEach(library.state.pins.filter { $0 != .hidden || library.state.showHidden }) { folder in
                    PinnedLink(folder: folder)
                }
            }.padding(16)
        }.navigationTitle("Pinned")
            .toolbar { Button("Edit") { edit = true } }
            .sheet(isPresented: $edit) { EditPins() }
    }
}

private struct EditPins: View {
    @Environment(Library.self) private var library
    @Environment(\.dismiss) private var dismiss
    private var suggestions: [Folder] {
        let highlighted: [Folder] = [.people, .albumList, .trips, .memories, .featured, .media, .portraits, .photos]
        return (highlighted + Folder.allCases.filter { !highlighted.contains($0) })
            .filter { !library.state.pins.contains($0) && ($0 != .hidden || library.state.showHidden) }
    }
    var body: some View {
        NavigationStack {
            ScrollViewReader { proxy in
                List {
                    Section {
                        ForEach(library.state.pins) { folder in
                            pinRow(folder,pinned:true)
                                .accessibilityElement(children:.ignore)
                                .accessibilityLabel(folder.rawValue)
                                .accessibilityIdentifier("pinned."+folder.rawValue)
                                .id("pinned."+folder.rawValue)
                                .listRowInsets(EdgeInsets(top: 6, leading: 16, bottom: 6, trailing: 16))
                        }
                        .onMove { offsets, destination in library.change { $0.pins.move(fromOffsets: offsets, toOffset: destination) } }
                        .onDelete { offsets in library.change { $0.pins.remove(atOffsets:offsets) } }
                    }
                    Section("Suggestions") {
                        ForEach(suggestions) { folder in
                            Button {
                                _ = withAnimation {
                                    library.change { state in
                                        guard !state.pins.contains(folder) else { return }
                                        state.pins.append(folder)
                                    }
                                }
                            } label: { pinRow(folder, pinned: false) }
                            .accessibilityIdentifier("suggest."+folder.rawValue)
                            .listRowInsets(EdgeInsets(top: 6, leading: 16, bottom: 6, trailing: 16))
                            .listRowSeparator(.hidden)
                        }
                    }
                }
                .onChange(of: library.state.pins) { old, new in
                    guard new.count > old.count, let added = new.last else { return }
                    withAnimation(.snappy) { proxy.scrollTo("pinned."+added.rawValue) }
                }
            }
            .listStyle(.plain)
            .environment(\.editMode, .constant(.active))
            .navigationTitle("Pinned").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(role: .close) { dismiss() }.buttonStyle(.glass).tint(.primary).accessibilityIdentifier("pins.close")
                }
            }
        }
    }
    private func pinRow(_ folder: Folder, pinned: Bool) -> some View {
        HStack(spacing: 16) {
            if !pinned {Image(systemName:"plus.circle.fill").foregroundStyle(.green)}
            Text(folder.rawValue).font(.headline).foregroundStyle(Color.primary)
        }.frame(maxWidth:.infinity,minHeight: 42,alignment:.leading)
            .contentShape(.rect).listRowSeparator(.hidden)
    }
}

private struct ArrangeCollections: View {
    @Environment(Library.self) private var library
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        NavigationStack {
            List {
                ForEach(library.state.shelves) { shelf in
                    Text(shelf.rawValue).font(.headline).accessibilityIdentifier("order."+shelf.rawValue)
                }
                    .onMove { source, destination in
                        library.change { $0.shelves.move(fromOffsets: source, toOffset: destination) }
                    }
                Button("Restore Default Order") { library.change { $0.shelves = Shelf.allCases } }
            }
            .environment(\.editMode, .constant(.active))
            .navigationTitle("Reorder").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button(role: .confirm) { dismiss() }.accessibilityIdentifier("order.save") } }
        }
    }
}
