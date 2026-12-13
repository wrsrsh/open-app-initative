import SwiftUI
import MapKit
import LocalAuthentication

struct CollectionDetail: View {
    @Environment(Library.self) private var library
    @Environment(\.dismiss) private var dismiss
    let route: CollectionRoute
    @State private var actions = PhotoActions()
    @State private var filters: Set<Folder> = []
    @State private var deleting = false
    @State private var largeHeader = true
    @Namespace private var namespace
    private var album: Album? {
        if case let .album(id) = route { return library.state.albums.first(where: { $0.id == id }) }
        return nil
    }
    private var folder: Folder? {
        if case let .folder(folder) = route { return folder }
        return nil
    }
    private var title: String {
        if case let .group(title, _) = route { return title }
        return album?.name ?? folder?.rawValue ?? "Album"
    }
    private var rows: [Photo] {
        if let album { return library.items(album) }
        if let folder { return library.items(folder) }
        if case let .group(_, keys) = route {
            let keep = Set(keys)
            return library.visible.filter { keep.contains($0.id) }
        }
        return []
    }
    var body: some View {
        let protected = folder?.protected == true
        let activeFilters = folder == .screenshots ? filters.union([.screenshots]) : filters
        let items = protected ? rows : library.filtered(rows, by: activeFilters)
        let showHero = !protected && !items.isEmpty && !actions.selectionMode
        GeometryReader { geo in
            ZStack(alignment: .top) {
                if items.isEmpty {
                    ContentUnavailableView {
                        Label("No Photos or Videos", systemImage: folder?.symbol ?? "photo.on.rectangle")
                    } actions: {
                        if !filters.isEmpty { Button("Remove Filter") { filters = [] } }
                        if album != nil { Button("Add Photos") { actions.present(.manage, for: []) } }
                        if folder == .imports { PhotoImportButton() }
                    }
                } else {
                    ScrollView {
                        VStack(spacing: 2) {
                            if showHero, let cover = items.last {
                                hero(cover, items: items, height: min(geo.size.width * 1.22, geo.size.height * 0.68))
                            } else {
                                Color.clear.frame(height: geo.safeAreaInsets.top + 66)
                            }
                            GridContent(rows: items, actions: actions, namespace: namespace,
                                        columns: 3, square: library.state.squareGrid)
                            if !actions.selectionMode && folder == .trash {
                                Text("Photos and videos are permanently removed after 30 days. Each thumbnail shows the days left.")
                                    .font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.center)
                                    .padding(16)
                            }
                        }.padding(.bottom, 98)
                    }
                    .onScrollGeometryChange(for: Bool.self) { view in
                        view.contentOffset.y < min(geo.size.width * 1.22, geo.size.height * 0.68) - 126
                    } action: { _, large in largeHeader = large }
                }
                header(items, white: showHero && largeHeader, top: geo.safeAreaInsets.top)
            }
            .overlay(alignment: .bottom) {
                if actions.selectionMode {
                    SelectionControls(actions: actions, rows: items)
                        .padding(.bottom, geo.safeAreaInsets.bottom)
                }
            }
            .ignoresSafeArea()
        }
        .toolbarVisibility(.hidden, for: .navigationBar)
        .toolbarVisibility(actions.selectionMode ? .hidden : .visible, for: .tabBar)
        .photoActions(actions, in: namespace)
        .onAppear { actions.scope = folder; actions.albumID = album?.id }
        .alert("Delete Album?", isPresented: $deleting) {
            Button("Delete Album", role: .destructive) {
                if let id = album?.id {
                    library.change { $0.albums.removeAll { $0.id == id } }
                    dismiss()
                }
            }
            Button("Cancel", role: .cancel) {}
        } message: { Text("The photos and videos in this album will stay in your library.") }
        .onChange(of: items.map(\.id)) { _, keys in
            actions.chosen.formIntersection(keys)
            if keys.isEmpty { actions.clear() }
        }
    }

    private func header(_ items: [Photo], white: Bool, top: CGFloat) -> some View {
        HStack(spacing: 12) {
            if !actions.selectionMode {
                CircleControl("Back", "chevron.left") { dismiss() }.accessibilityIdentifier("album.back")
                if !white { Text(title).font(.headline).lineLimit(1) }
                Spacer()
                if folder?.protected != true {
                    Menu {
                        if album != nil {
                            Button("Edit Album", systemImage: "pencil") { actions.present(.manage, for: []) }
                        }
                        if !items.isEmpty {
                            Button("Share", systemImage: "square.and.arrow.up") { actions.share(items, library: library) }
                            Button("Start Slideshow", systemImage: "play.rectangle") { actions.present(.slideshow, for: items) }
                        }
                        if album != nil {
                            Button("Delete Album", systemImage: "trash", role: .destructive) { deleting = true }
                        }
                    } label: {
                        Image(systemName: "ellipsis").font(.system(size: 20, weight: .medium))
                            .frame(width: 44, height: 44).glassEffect(.regular.interactive(), in: .circle)
                    }
                    .buttonStyle(.plain).accessibilityLabel("More").accessibilityIdentifier("album.more")
                }
            } else { Spacer() }
            if !items.isEmpty || !filters.isEmpty {
                SelectButtons(actions: actions, rows: items, filter: folder?.protected == true ? nil : $filters, canSelectAll: true)
            }
        }
        .padding(.horizontal, 16).padding(.top, top).padding(.bottom, 14)
        .background {
            if !white {
                Rectangle().fill(.regularMaterial).mask(LinearGradient(colors: [.white, .white, .white, .clear], startPoint: .top, endPoint: .bottom))
            }
        }
        .environment(\.colorScheme, white ? .dark : scheme)
    }
    @Environment(\.colorScheme) private var scheme
    private func hero(_ item: Photo, items: [Photo], height: CGFloat) -> some View {
        Color.clear.frame(height: height)
            .overlay { Thumbnail(item: item, size: 1600) }.clipped()
            .overlay { LinearGradient(colors: [.clear, .clear, .black.opacity(0.32)], startPoint: .top, endPoint: .bottom) }
            .overlay(alignment: .bottomLeading) {
                HStack(alignment: .bottom) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(title).font(.largeTitle.bold()).lineLimit(2)
                        Label("\(items.count) Item\(items.count == 1 ? "" : "s")", systemImage: folder?.symbol ?? "rectangle.stack")
                            .font(.subheadline.weight(.medium))
                    }
                    Spacer()
                    Button { actions.present(.slideshow, for: items) } label: {
                        Image(systemName: "play.fill").frame(width: 40, height: 40).background(.ultraThinMaterial, in: .circle)
                    }.accessibilityLabel("Play Slideshow")
                }
                .foregroundStyle(.white).padding(16)
            }
    }
}

struct PrivateFolder: View {
    @Environment(Library.self) private var library
    @Environment(\.scenePhase) private var phase
    @Environment(\.dismiss) private var dismiss
    let folder: Folder
    @State private var unlocked = false
    @State private var error: String?
    #if DEBUG && targetEnvironment(simulator)
    @State private var fixtureChallenge = false
    private var mayConfirmExample: Bool {
        let arguments = ProcessInfo.processInfo.arguments
        guard library.root.lastPathComponent == "FixtureLibrary",
              arguments.contains("-fixture-library"), arguments.contains("-confirm-example-albums") else { return false }
        return library.state.photos.allSatisfy { item in
            if item.sample != nil { return true }
            // Imported files never receive this marker. Require the originating
            // bundled video to still be present in this isolated catalog.
            guard !item.isVideo, item.file.hasSuffix(".jpg"),
                  let sourceID = item.exampleFrameSource, let source = library.photo(sourceID),
                  source.isVideo, let sample = source.sample, sample.file == source.file else { return false }
            return Bundle.main.photoResource(sample.file) != nil
        }
    }
    #endif
    var body: some View {
        Group {
            if unlocked || !library.state.lockCollections {
                CollectionDetail(route: .folder(folder))
            } else {
                VStack(spacing: 20) {
                    Image(systemName: "lock.fill").font(.largeTitle).foregroundStyle(.secondary)
                    Text("Use Face ID or Enter Your Passcode to View This Album")
                        .font(.headline).multilineTextAlignment(.center).frame(maxWidth: 298)
                    Button("View Album") {
                        #if DEBUG && targetEnvironment(simulator)
                        // XCTest cannot enter a system passcode. Confine the simulated
                        // decision to the separate catalog of bundled sample media.
                        if mayConfirmExample { fixtureChallenge = true; return }
                        #endif
                        Task {
                            do {
                                try await PrivateAccess.unlock()
                                unlocked = true
                            } catch { self.error = error.localizedDescription }
                        }
                    }.font(.callout).accessibilityIdentifier("private.open")
                    if let error { Text(error).font(.footnote).foregroundStyle(.secondary) }
                }
                .navigationTitle(folder.rawValue)
                .navigationBarTitleDisplayMode(.inline)
                .toolbarVisibility(.hidden, for: .tabBar)
            }
        }
        #if DEBUG && targetEnvironment(simulator)
        .alert("Open the sample album?", isPresented: $fixtureChallenge) {
            Button("Cancel", role: .cancel) {}
            Button("Show Examples") { if mayConfirmExample { unlocked = true } }
        } message: { Text("This test uses the bundled example library only.") }
        #endif
        .onChange(of: phase) { _, state in
            if state == .background && library.state.lockCollections { unlocked = false }
        }
    }
}

struct PlacesView: View {
    @Environment(Library.self) private var library
    private static let sampleLocations: [String: CLLocationCoordinate2D] = [
        "Vík": .init(latitude: 63.42, longitude: -19.0), "Amalfi": .init(latitude: 40.63, longitude: 14.6),
        "New York": .init(latitude: 40.76, longitude: -73.97), "Portland": .init(latitude: 45.52, longitude: -122.68),
        "Banff": .init(latitude: 51.18, longitude: -115.57), "Santa Cruz": .init(latitude: 36.97, longitude: -122.03),
        "Bergen": .init(latitude: 60.39, longitude: 5.32), "Yosemite": .init(latitude: 37.75, longitude: -119.6)
    ]
    var body: some View {
        let groups = Dictionary(grouping: library.items(.map), by: \.place)
        VStack(spacing: 0) {
            Map {
                ForEach(groups.keys.sorted(), id: \.self) { place in
                    if let photos = groups[place], let photo = photos.last,
                       let point = photos.last(where: { $0.coordinate != nil })?.coordinate?.coordinate ??
                        (photos.contains(where: { $0.sample != nil && $0.location.isEmpty }) ? Self.sampleLocations[place] : nil) {
                        Annotation(place, coordinate: point) {
                            NavigationLink(value: CollectionRoute.group(title: place, ids: groups[place]?.map(\.id) ?? [])) {
                                Thumbnail(item: photo, size: 160).frame(width: 50, height: 50).clipShape(.rect(cornerRadius: 8))
                                    .overlay { RoundedRectangle(cornerRadius: 8).stroke(.white, lineWidth: 2) }
                            }
                        }
                    }
                }
            }
            .mapStyle(.standard(elevation: .flat))
            .frame(maxHeight: .infinity)
            List {
                Section {
                    ForEach(groups.keys.sorted(), id: \.self) { place in
                        NavigationLink(value: CollectionRoute.group(title: place, ids: groups[place]?.map(\.id) ?? [])) {
                            LabeledContent(place, value: "\(groups[place]?.count ?? 0)")
                        }
                    }
                } header: { Text("Places") } footer: {
                    Text("Maps uses saved photo coordinates and places chosen in Maps. Example trips have illustrative pins. Names entered without a pin appear only here.")
                }
            }
            .frame(maxHeight: 260)
        }
        .navigationTitle("Map").navigationBarTitleDisplayMode(.inline)
    }
}
