import SwiftUI

/// Pinned categories open the same local data as the corresponding Collections shelves.
struct PinnedCategory: View {
    @Environment(Library.self) private var library
    let folder: Folder
    @State private var actions = PhotoActions()
    @Namespace private var namespace

    var body: some View {
        Group {
            switch folder {
            case .trips: trips
            case .media:
                List([Folder.videos, .photos, .portraits, .panorama, .screenshots]) { entry in
                    NavigationLink(value: CollectionRoute.folder(entry)) {
                        HStack {
                            Label(entry.rawValue, systemImage: entry.symbol)
                            Spacer()
                            Text(String(library.items(entry).count)).foregroundStyle(.secondary)
                        }
                    }.accessibilityIdentifier("media." + entry.rawValue)
                }
            case .memories: memories
            default: EmptyView()
            }
        }
        .navigationTitle(folder.rawValue)
        .photoActions(actions, in: namespace)
    }

    @ViewBuilder private var trips: some View {
        let groups = library.locationGroups
        if groups.isEmpty {
            ContentUnavailableView("No Trips", systemImage: "airplane",
                                   description: Text("Add a location in Info to see groups of photos by place."))
        } else {
            List {
                ForEach(groups, id: \.0) { place, photos in
                    NavigationLink(value: CollectionRoute.group(title: place, ids: photos.map(\.id))) {
                        HStack(spacing: 14) {
                            Card(title: "", photo: photos.last, icon: nil).frame(width: 62, height: 62)
                            VStack(alignment: .leading, spacing: 3) {
                                Text(place).font(.headline)
                                Text(photos.summary).font(.subheadline).foregroundStyle(.secondary)
                                if photos.allSatisfy({ $0.sample != nil && $0.location.isEmpty }) {
                                    Text("Example location").font(.caption).foregroundStyle(.secondary)
                                } else if photos.contains(where: { $0.coordinate != nil }) {
                                    Text("Includes saved coordinates").font(.caption).foregroundStyle(.secondary)
                                }
                            }
                        }
                    }.accessibilityIdentifier("trip." + place)
                }
            }
        }
    }

    @ViewBuilder private var memories: some View {
        if library.memories.isEmpty {
            ContentUnavailableView("No Memories Available", systemImage: "memories",
                                   description: Text("Save a slideshow to see it here."))
        } else {
            List(library.memories) { album in
                let photos = library.items(album)
                Button {
                    actions.present(.slideshow, for: photos, memory: album)
                } label: {
                    HStack(spacing: 12) {
                        Card(title: "", photo: photos.last, icon: "play.fill").frame(width: 62, height: 62)
                        Text(album.name).font(.headline)
                    }
                }.disabled(photos.isEmpty).accessibilityIdentifier("memory." + album.name)
            }
        }
    }
}

extension Library {
    /// Use the user-visible place name for grouping. Original GPS values are never inferred.
    var locationGroups: [(String, [Photo])] {
        let places = Dictionary(grouping: items(.trips), by: \.place)
        return places.sorted {
            let a = $0.value.last?.captured ?? .distantPast
            let b = $1.value.last?.captured ?? .distantPast
            return a == b ? $0.key < $1.key : a > b
        }
    }
}
