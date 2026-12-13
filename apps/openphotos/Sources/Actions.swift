import SwiftUI
import PhotosUI
import MapKit
import UniformTypeIdentifiers

struct SharedItems: Identifiable {
    let id = UUID()
    let urls: [URL]
    let photoIDs: Set<String>
    func cleanUp() {
        for url in urls where url.lastPathComponent.hasPrefix("OpenPhotos-") &&
            url.deletingLastPathComponent().standardizedFileURL.path == URL.temporaryDirectory.standardizedFileURL.path {
            try? FileManager.default.removeItem(at: url)
        }
    }
}

struct SystemShare: UIViewControllerRepresentable {
    let payload: SharedItems
    let finished: (Bool) -> Void

    func makeUIViewController(context: Context) -> UIActivityViewController {
        let view = UIActivityViewController(activityItems: payload.urls, applicationActivities: nil)
        view.completionWithItemsHandler = { _, success, _, _ in
            Task { @MainActor in
                finished(success)
                payload.cleanUp()
            }
        }
        return view
    }
    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}

struct ViewerRequest: Identifiable {
    let id: String
    let list: [String]
    let scope: Folder?
    let albumID: String?
    init(_ item: Photo, _ items: [Photo], scope: Folder? = nil, albumID: String? = nil) {
        id = item.id
        list = items.map(\.id)
        self.scope = scope
        self.albumID = albumID
    }
}

@MainActor @Observable final class PhotoActions {
    enum Route: String, Identifiable {
        case add, create, time, place, keywords, slideshow, description, manage, copyEdits
        var id: Self { self }
    }
    var chosen = Set<String>()
    var selectionMode = false
    var showSelected = false
    var pending: [Photo] = []
    var request: ViewerRequest?
    var sharing: SharedItems?
    var working = false
    var route: Route?
    var alert: String?
    var hideConfirmation = false
    var confirmRemove = false
    var scope: Folder?
    var albumID: String?
    var memory: Album?

    func select(_ item: Photo) {
        if !chosen.insert(item.id).inserted { chosen.remove(item.id) }
    }
    func clear() {
        showSelected = false
        selectionMode = false
        chosen = []
    }
    func present(_ route: Route, for items: [Photo], memory: Album? = nil) {
        pending = items
        self.memory = memory
        self.route = route
    }
    func showViewer(_ item: Photo, in rows: [Photo]) {
        request = ViewerRequest(item, rows, scope: scope, albumID: albumID)
    }
    func share(_ items: [Photo], library: Library, copy: Bool = false) {
        guard !working, !items.isEmpty else { return }
        working = true
        Task {
            defer { working = false }
            var urls: [URL] = []
            do {
                for item in items {
                    let url = try await PhotoRenderer.shareURL(library.mediaURL(item), item: item)
                    urls.append(url)
                }
                let payload = SharedItems(urls: urls, photoIDs: Set(items.map(\.id)))
                if copy {
                    var data: [[String: Any]] = []
                    defer { payload.cleanUp() }
                    for url in urls {
                        let type = UTType(filenameExtension: url.pathExtension)?.identifier ?? UTType.data.identifier
                        data.append([type: try Data(contentsOf: url, options: [.mappedIfSafe])])
                    }
                    UIPasteboard.general.setItems(data, options: [.localOnly: true])
                } else {
                    sharing = payload
                }
            } catch {
                SharedItems(urls: urls, photoIDs: []).cleanUp()
                alert = error.localizedDescription
            }
        }
    }
}

private struct PresentationHost: ViewModifier {
    @Environment(\.colorScheme) private var appearance
    @Environment(Library.self) var library
    @Bindable var actions: PhotoActions
    let namespace: Namespace.ID

    private var sheet: Binding<PhotoActions.Route?> {
        Binding(get: { actions.route == .slideshow ? nil : actions.route },
                set: { if actions.route != .slideshow { actions.route = $0 } })
    }
    private var playing: Binding<Bool> {
        Binding(get: { actions.route == .slideshow },
                set: { if !$0 && actions.route == .slideshow { actions.route = nil } })
    }

    func body(content: Content) -> some View {
        content
            .overlay {
                if actions.working {
                    ProgressView("Preparing…").padding(22)
                        .glassEffect(.regular, in: .rect(cornerRadius: 20))
                }
            }
            .sheet(item: $actions.sharing) { data in
                SystemShare(payload: data) { success in
                    if success { library.update(data.photoIDs) { $0.shared = .now } }
                }
                .presentationDetents([.medium, .large])
            }
            .fullScreenCover(isPresented: playing) {
                Slideshow(items: actions.pending, memory: actions.memory, appearance: appearance)
            }
            .sheet(item: sheet) { route in
                switch route {
                case .add: AlbumChooser(items: actions.pending)
                case .create: AlbumComposer(seed: actions.pending)
                case .slideshow: EmptyView()
                case .copyEdits:
                    if let photo = actions.pending.first { CopyEditsSheet(edit: photo.edit) }
                case .time, .place, .keywords, .description:
                    MetadataEditor(items: actions.pending, route: route)
                case .manage:
                    if let album = library.state.albums.first(where: { $0.id == actions.albumID }) {
                        if album.sharePlan != nil { SharedAlbumEditor(album:album) }
                        else { AlbumComposer(seed: library.items(album), album: album) }
                    }
                }
            }
            .fullScreenCover(item: $actions.request) { request in
                ViewerScreen(request: request)
                    .navigationTransition(.zoom(sourceID: request.id, in: namespace))
            }
            .confirmationDialog(actions.pending.count == 1 ? "This item can be found in the Hidden album." : "These items can be found in the Hidden album.",
                                isPresented: $actions.hideConfirmation, titleVisibility: .visible) {
                Button(actions.pending.count == 1 ? "Hide \(actions.pending.first?.isVideo == true ? "Video" : "Photo")" : "Hide \(actions.pending.summary)", role: .destructive) {
                    library.update(Set(actions.pending.map(\.id))) { $0.hidden = true }
                    actions.clear()
                }
            }
            .confirmationDialog("Remove from Album?", isPresented: $actions.confirmRemove, titleVisibility: .visible) {
                Button("Remove from Album", role: .destructive) {
                    let keys = Set(actions.pending.map(\.id))
                    library.change { next in
                        if let index = next.albums.firstIndex(where: { $0.id == actions.albumID }) {
                            next.albums[index].items.removeAll(where: { keys.contains($0) })
                        }
                    }
                    actions.clear()
                }
            } message: { Text("These items will remain in your library.") }
            .alert("OpenPhotos", isPresented: Binding(get: { actions.alert != nil }, set: { if !$0 { actions.alert = nil } })) {
                Button("OK", role: .cancel) {}
            } message: { Text(actions.alert ?? "") }
    }
}

extension View {
    func photoActions(_ host: PhotoActions, in namespace: Namespace.ID) -> some View {
        modifier(PresentationHost(actions: host, namespace: namespace))
    }
}

struct MoreMenu: View {
    @Environment(Library.self) private var library
    let actions: PhotoActions
    let items: [Photo]
    var showFavorite = false
    var context = false
    private var ids: Set<String> { Set(items.map(\.id)) }
    private var allFavorite: Bool { items.allSatisfy(\.favorite) }

    var body: some View {
        if actions.scope == .trash {
            Button("Recover", systemImage: "arrow.uturn.backward") {
                library.recover(ids)
                actions.clear()
            }
        } else {
            ControlGroup {
                Button("Copy", systemImage: "doc.on.doc") { actions.share(items, library: library, copy: true) }
                Button("Duplicate", systemImage: "plus.square.on.square") {
                    library.duplicate(ids)
                    actions.clear()
                }
                if items.first?.hidden == true {
                    Button("Unhide", systemImage: "eye") {
                        library.update(ids) { $0.hidden = false }
                        actions.clear()
                    }
                } else {
                    Button("Hide", systemImage: "eye.slash") {
                        actions.pending = items
                        actions.hideConfirmation = true
                    }
                }
            }
            Section {
                if showFavorite {
                    Button(allFavorite ? "Unfavorite" : "Favorite", systemImage: allFavorite ? "heart.slash" : "heart") {
                        let value = !allFavorite
                        library.update(ids) { $0.favorite = value }
                    }
                }
                if context {
                    Button("Share", systemImage: "square.and.arrow.up") { actions.share(items, library: library) }
                }
                Button("Start Slideshow", systemImage: "play.rectangle") {
                    actions.present(.slideshow, for: items)
                }
            }
            Section {
                Button("Add to Album", systemImage: "photo.on.rectangle") {
                    actions.present(.add, for: items)
                }
                Menu("Adjust Info", systemImage: "info.circle") {
                    Button("Adjust Date & Time", systemImage: "calendar") { actions.present(.time, for: items) }
                    Button("Adjust Location", systemImage: "mappin") { actions.present(.place, for: items) }
                    Button("Edit Keywords", systemImage: "tag") { actions.present(.keywords, for: items) }
                    Button("Image Description", systemImage: "text.bubble") { actions.present(.description, for: items) }
                    Menu("Rating", systemImage: "star") {
                        ForEach(0...5, id: \.self) { score in
                            Button(score == 0 ? "Clear Rating" : String(repeating: "★", count: score)) {
                                library.update(ids) { $0.rating = score }
                            }
                        }
                    }
                }
                if let item = items.first, !item.edit.availableEdits.isEmpty, !item.isVideo, items.count == 1 {
                    Button("Copy Edits", systemImage: "doc.on.clipboard") { actions.present(.copyEdits, for: items) }
                }
                if let edit = library.copiedEdit, items.contains(where: { !$0.isVideo }) {
                    Button("Paste Edits", systemImage: "doc.on.clipboard") {
                        library.update(ids) { if !$0.isVideo { edit.apply(to: &$0.edit) } }
                    }
                }
                if let photo = items.first, items.count == 1 && !photo.isVideo && !photo.hidden && !photo.isScreenshot {
                    let excluded = photo.excludedFromFeatured == true
                    Button(excluded ? "Allow in Featured Photos" : "Feature Less", systemImage: excluded ? "sparkles" : "hand.thumbsdown") {
                        library.update(ids) { $0.excludedFromFeatured = !excluded }
                    }
                }
                if actions.albumID != nil {
                    Button("Remove from Album", systemImage: "minus.circle", role: .destructive) {
                        actions.pending = items
                        actions.confirmRemove = true
                    }
                }
            }
        }
    }
}

struct TrashButton: View {
    @Environment(Library.self) private var library
    @State private var confirming = false
    let items: [Photo]
    var permanent = false
    var label: String?
    var after: () -> Void
    private var itemLabel: String { items.count == 1 ? (items.first?.isVideo == true ? "Video" : "Photo") : items.summary }
    private var message: String {
        if permanent { return "These items will be permanently deleted from OpenPhotos. You cannot undo this action." }
        if items.count == 1 { return "This \(itemLabel.lowercased()) will be deleted from the library. It will be in Recently Deleted for 30 days." }
        return "These items will be moved to Recently Deleted for 30 days."
    }
    var body: some View {
        Group {
            if let label {
                Button(label, role: .destructive) { confirming = true }
                    .buttonStyle(.glass).controlSize(.large)
            } else {
                CircleControl("Delete", "trash", size: 48) { confirming = true }
            }
        }
        .disabled(items.isEmpty).accessibilityIdentifier("action.delete")
        .confirmationDialog(message, isPresented: $confirming, titleVisibility: .visible) {
            Button(permanent ? "Delete Permanently" : "Delete \(itemLabel)", role: .destructive) {
                let keys = Set(items.map(\.id))
                if permanent { library.purge(keys) } else { library.moveToTrash(keys) }
                after()
            }
            Button("Cancel", role: .cancel) {}
        }
    }
}

struct MetadataEditor: View {
    @Environment(Library.self) private var library
    @Environment(\.dismiss) private var dismiss
    let items: [Photo]
    let route: PhotoActions.Route
    @State private var date = Date()
    @State private var text = ""
    @State private var places: [MKMapItem] = []
    @State private var coordinate: PlaceCoordinate?
    @State private var selectedName = ""
    @State private var timeZoneID = TimeZone.current.identifier
    @State private var prepared = false
    @State private var placeError: String?
    @State private var searching = false
    @State private var editingClock = false
    @FocusState private var focus: Bool

    private var title: String {
        switch route {
        case .place: "Adjust Location"
        case .time: "Adjust Date & Time"
        case .keywords: "Keywords"
        default: "Image Description"
        }
    }

    var body: some View {
        NavigationStack {
            Form {
                if route == .time {
                    Section {
                        LabeledContent("Original", value: originalStamp)
                        LabeledContent("Adjusted", value: adjustedStamp)
                    }
                    Section {
                        DatePicker("Date", selection: $date,displayedComponents:.date)
                            .environment(\.timeZone, zone).datePickerStyle(.graphical)
                        Button {
                            withAnimation(.snappy) {editingClock.toggle()}
                        } label:{
                            HStack {
                                Text("Time").foregroundStyle(Color.primary)
                                Spacer()
                                Text(date,style:.time).environment(\.timeZone,zone)
                                    .padding(.horizontal,9).padding(.vertical,5)
                                    .background(.quaternary,in:.rect(cornerRadius:9))
                            }.contentShape(.rect)
                        }.accessibilityIdentifier("metadata.clock")
                        if editingClock {
                            DatePicker("Time",selection:$date,displayedComponents:.hourAndMinute)
                                .datePickerStyle(.wheel).labelsHidden().frame(maxWidth:.infinity)
                                .environment(\.timeZone,zone)
                        }
                        NavigationLink { ZoneEditor(zone: $timeZoneID) } label: {
                            LabeledContent("Time Zone", value: timeZoneID.replacingOccurrences(of: "_", with: " "))
                        }
                    }
                    if let first = items.first, let original = first.originalDate, items.count == 1 {
                        Button("Restore Original Date & Time") {
                            date = original
                            timeZoneID = first.originalZone ?? TimeZone.current.identifier
                        }
                    }
                    if items.count > 1 { Text("All selected items will shift by the same amount.") }
                } else if route == .place {
                    Section {
                        TextField("Enter New Location", text: $text)
                            .focused($focus).onSubmit { search() }.submitLabel(.search)
                            .accessibilityIdentifier("metadata.place")
                        Button("Find on Maps", action: search).disabled(searching || text.isEmpty)
                        if !text.isEmpty { Button("Clear Location", role: .destructive) { text = ""; places = []; coordinate = nil } }
                    } footer: { Text("Enter a place name, or use Find on Maps to send this query to Apple Maps.") }
                    if searching { ProgressView() }
                    if let placeError { Text(placeError).font(.footnote).foregroundStyle(.secondary) }
                    if let coordinate, selectedName == text { GeoPreview(name: text, point: coordinate) }
                    if !places.isEmpty {
                        Section("Map Locations") {
                            ForEach(Array(places.enumerated()), id: \.offset) { index, place in
                                Button {
                                    text = place.name ?? text
                                    selectedName = text
                                    coordinate = PlaceCoordinate(place.location.coordinate)
                                    places = []
                                } label: {
                                    VStack(alignment: .leading) {
                                        Text(place.name ?? "")
                                        Text(place.address?.fullAddress ?? "").font(.caption).foregroundStyle(.secondary)
                                    }
                                }.accessibilityIdentifier("metadata.result.\(index)")
                            }
                        }
                    }
                } else {
                    Section {
                        TextField(route == .keywords ? "Enter Keywords" : "Add a description",
                                  text: $text, axis: .vertical).lineLimit(3...8).focused($focus)
                            .accessibilityIdentifier("metadata." + route.rawValue)
                    } footer: {
                        Text(route == .keywords ? "Separate keywords with commas. They are searchable on this device." :
                                "VoiceOver uses this description for images in OpenPhotos.")
                    }
                }
            }
            .navigationTitle(title).navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(role: .cancel) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(role: .confirm, action: save).accessibilityIdentifier("metadata.save")
                }
            }
            .onAppear {
                guard !prepared else { return }
                prepared = true
                date = items.first?.captured ?? .now
                timeZoneID = items.first?.timeZone.identifier ?? TimeZone.current.identifier
                switch route {
                case .place:
                    text = items.first?.location ?? ""
                    selectedName = text
                    coordinate = items.first?.coordinate
                case .keywords: text = items.first?.keywords ?? ""
                case .description: text = items.first?.accessibilityText ?? ""
                default: break
                }
                focus = route != .time
            }
        }
    }

    private var zone: TimeZone { TimeZone(identifier: timeZoneID) ?? .current }
    private var originalStamp: String {
        guard let first = items.first else { return date.formatted() }
        return stamp(first.originalDate ?? first.captured, in: first.originalZone.flatMap(TimeZone.init(identifier:)) ?? first.timeZone)
    }
    private var adjustedStamp: String { stamp(date, in: zone) }
    private func stamp(_ time: Date, in zone: TimeZone) -> String {
        var style = Date.FormatStyle(date: .abbreviated, time: .standard)
        style.timeZone = zone
        return time.formatted(style)
    }

    private func search() {
        let query=text.trimmingCharacters(in:.whitespacesAndNewlines)
        guard !query.isEmpty else {return}
        let request = MKLocalSearch.Request()
        request.naturalLanguageQuery = query
        searching = true
        placeError = nil
        Task {
            defer { searching = false }
            do {
                let matches=try await MKLocalSearch(request: request).start().mapItems
                guard text.trimmingCharacters(in:.whitespacesAndNewlines)==query else {return}
                places=matches
                if places.isEmpty { placeError = "No matches. You can still save the place name." }
            } catch { places = []; placeError = "Maps is unavailable. You can save a name without a location pin." }
        }
    }

    private func save() {
        let shift = date.timeIntervalSince(items.first?.captured ?? date)
        library.update(Set(items.map(\.id))) { item in
            switch route {
            case .time:
                if item.originalDate == nil {
                    item.originalDate = item.captured
                    item.originalZone = item.timeZone.identifier
                }
                item.captured = item.captured.addingTimeInterval(shift)
                item.zoneID = timeZoneID
            case .place:
                item.location = text.trimmingCharacters(in: .whitespacesAndNewlines)
                item.coordinate = text == selectedName ? coordinate : nil
            case .keywords: item.keywords = text
            case .description: item.accessibilityText = text
            default: break
            }
        }
        dismiss()
    }
}
