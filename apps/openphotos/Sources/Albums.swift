import SwiftUI

struct AlbumsList: View {
    @Environment(Library.self) private var library
    @State private var create=false
    @State private var sortName=false
    @State private var compact=false
    @State private var page:AlbumsTab
    init(_ initial:AlbumsTab = .personal){_page=State(initialValue:initial)}
    var body:some View {
        VStack(spacing:6) {
            Picker("Albums",selection:$page) {
                ForEach(AlbumsTab.allCases) { item in Text(item.rawValue).tag(item) }
            }.pickerStyle(.segmented).padding(.horizontal)
            if page == .activity {SharingActivity()}
            else {
                let items=page == .shared ? library.sharedAlbums:library.albums
                if items.isEmpty {empty}
                else {grid(items)}
            }
        }
        .navigationTitle("Albums").navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement:.topBarTrailing) {
                Button("New Album",systemImage:"plus") {create=true}
                    .accessibilityIdentifier("albums.new")
                Menu("More",systemImage:"ellipsis") {
                    Toggle("Sort by Name",isOn:$sortName)
                    Toggle("Compact View",isOn:$compact)
                }.disabled(page == .activity)
            }
        }
        .sheet(isPresented:$create) {
            if page == .personal {AlbumComposer(seed:[])}
            else {SharedAlbumEditor()}
        }
    }
    private var empty:some View {
        VStack(spacing:14) {
            Image(systemName:page == .personal ? "rectangle.stack":"person.2").font(.largeTitle).foregroundStyle(.secondary)
            Text(page == .personal ? "Albums":"Shared Albums").font(.title2.bold())
            Text(page == .personal ? "Gather related photos and videos in one place." :
                "Prepare a collection and a participant list on this device. You choose when and where to send the photos.")
                .font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.center)
            Button(page == .personal ? "New Album":"Start Sharing") {create=true}
                .buttonStyle(.borderedProminent).buttonBorderShape(.capsule).accessibilityIdentifier("albums.begin")
            Spacer()
        }.padding(30)
    }
    private func grid(_ rows:[Album])->some View {
        let albums=sortName ? rows.sorted{$0.name.localizedStandardCompare($1.name) == .orderedAscending}:rows
        return ScrollView {
            LazyVGrid(columns:Array(repeating:GridItem(.flexible()),count:compact ? 3:2),spacing:18) {
                ForEach(albums) { album in
                    NavigationLink(value:CollectionRoute.album(album.id)) {
                        VStack(alignment:.leading,spacing:6) {
                            let photos=library.items(album)
                            Card(title:"",photo:photos.last,icon:album.sharePlan == nil ? nil:"person.2.fill")
                            Text(album.name).lineLimit(1)
                            Text("\(photos.count)").font(.footnote).foregroundStyle(.secondary)
                        }
                    }.buttonStyle(.plain).accessibilityIdentifier("albums.item."+album.name)
                }
            }.padding()
        }
    }
}

struct AlbumChooser: View {
    @Environment(Library.self) private var library
    @Environment(\.dismiss) private var dismiss
    let items: [Photo]
    @State private var saveFailed = false
    @State private var create = false
    @State private var query = ""
    var body: some View {
        NavigationStack {
            Group {
                if library.albums.isEmpty {
                    ContentUnavailableView {
                        Label("No Albums Available", systemImage: "rectangle.stack")
                    } actions: { Button("New Album") { create = true }.accessibilityIdentifier("album.first") }
                } else {
                    List(library.albums.filter { query.isEmpty || $0.name.localizedStandardContains(query) }) { album in
                        let members = Set(album.items)
                        let included = !items.isEmpty && items.allSatisfy { members.contains($0.id) }
                        Button {
                            if library.add(items.map(\.id), to: album.id) { dismiss() }
                            else { saveFailed = true }
                        } label: {
                            HStack(spacing: 12) {
                                let rows = library.items(album)
                                Card(title: "", photo: rows.last, icon: nil).frame(width: 58, height: 58)
                                VStack(alignment: .leading) {
                                    Text(album.name).font(.headline)
                                    Text("\(rows.count)").font(.caption).foregroundStyle(.secondary)
                                }
                                Spacer(minLength: 4)
                                if included {
                                    Image(systemName: "checkmark.circle.fill").foregroundStyle(.tint)
                                        .accessibilityHidden(true)
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(included ? .isSelected : [])
                        .accessibilityHint(included ? "Already in this album. Close the chooser." : "Add to this album.")
                        .accessibilityIdentifier("album.add."+album.name)
                    }.searchable(text: $query)
                }
            }
            .navigationTitle("Add to Album").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(role: .cancel) { dismiss() } }
                ToolbarItem(placement: .primaryAction) {
                    Button("New Album", systemImage: "plus") { create = true }
                }
            }
            .alert("Couldn’t Add to Album", isPresented: $saveFailed) {
                Button("OK", role: .cancel) {}
            } message: { Text("Check the items are still available and there’s space on this device.") }
            .sheet(isPresented: $create) { AlbumComposer(seed: items) { dismiss() } }
        }
    }
}

struct AlbumComposer: View {
    @Environment(Library.self) private var library
    @Environment(\.dismiss) private var dismiss
    let seed: [Photo]
    var album: Album? = nil
    var finished: (() -> Void)? = nil
    @State private var name = ""
    @State private var chosen = Set<String>()
    @State private var picker = false
    @State private var failed = false
    @FocusState private var editing: Bool
    var body: some View {
        let selected = library.visible.filter { chosen.contains($0.id) }
        NavigationStack {
            ScrollView {
                VStack(spacing: 8) {
                    Color(uiColor: .secondarySystemFill)
                        .frame(width: 200, height: 200)
                        .overlay {
                            if let last = selected.last { Thumbnail(item: last, size: 720) }
                            else { Image(systemName: "photo.fill").font(.title).foregroundStyle(.tertiary) }
                        }
                        .clipShape(.rect(cornerRadius: 20))
                    Button(selected.isEmpty ? "Add Photos" : "Edit Photos (\(selected.count))") { picker = true }
                        .smallPill().accessibilityIdentifier("album.pick")
                    TextField("Album Name", text: $name)
                        .padding(.horizontal, 16).frame(height: 52)
                        .background(Color(uiColor: .secondarySystemGroupedBackground), in: .capsule)
                        .padding(.top, 24).focused($editing).accessibilityIdentifier("album.name")
                        .onSubmit { save(selected) }
                }.padding(.horizontal, 16).padding(.top, 1)
            }
            .background(Color(uiColor: .systemGroupedBackground))
            .navigationTitle(album == nil ? "New Album" : "Edit Album")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(role: .cancel) { dismiss() }.accessibilityIdentifier("album.cancel")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(role: .confirm) { save(selected) }.accessibilityIdentifier("album.save")
                }
            }
            .onAppear {
                name = album?.name ?? ""
                chosen = Set(seed.map(\.id))
                editing = true
            }
            .alert("Couldn’t Save Album", isPresented: $failed) {
                Button("OK", role: .cancel) {}
            } message: { Text("Check the album and available storage, then try again.") }
            .sheet(isPresented: $picker) { AlbumSelection(chosen: $chosen) }
        }
    }
    private func save(_ selected: [Photo]) {
        let saved: Bool
        if let album {
            guard let idx = library.state.albums.firstIndex(where: { $0.id == album.id }) else {
                failed = true
                return
            }
            let visible = Set(library.visible.map(\.id))
            let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
            saved = library.change { next in
                next.albums[idx].name = trimmed.isEmpty ? "Untitled" : trimmed
                next.albums[idx].items = next.albums[idx].items.filter { !visible.contains($0) } + selected.map(\.id)
            }
        } else { saved = library.createAlbum(name, ids: selected.map(\.id)) }
        guard saved else { failed = true; return }
        dismiss()
        finished?()
    }
}

struct AlbumSelection: View {
    @Environment(Library.self) private var library
    @Environment(\.dismiss) private var dismiss
    @Binding var chosen: Set<String>
    @State private var draft = Set<String>()
    @State private var query = ""
    var body: some View {
        let items = library.visible.filter { $0.matches(query, albums: library.albums) }
        NavigationStack {
            ScrollView {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 1.6), count: 3), spacing: 1.6) {
                    ForEach(items) { item in
                        Button {
                            if !draft.insert(item.id).inserted { draft.remove(item.id) }
                        } label: { PhotoCell(item: item, choosing: true, selected: draft.contains(item.id)) }
                        .buttonStyle(.plain).accessibilityIdentifier("picker.\(item.id)")
                    }
                }
            }
            .defaultScrollAnchor(.bottom)
            .defaultScrollAnchor(.top, for: .alignment)
            .searchable(text: $query)
            .navigationTitle(draft.isEmpty ? "Add Photos" : "\(draft.count) Selected")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button(role: .cancel) { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(role: .confirm) { chosen = draft; dismiss() }.accessibilityIdentifier("picker.save")
                }
            }
            .onAppear { draft = chosen }
        }
    }
}
