import SwiftUI

struct PhotoCell: View {
    let item: Photo
    var choosing = false
    var selected = false
    var square = true
    var badges = true
    var small = false
    var detailed = false
    var body: some View {
        Color.clear.aspectRatio(1, contentMode: .fit)
            .overlay {
                tile.padding(square ? 0 : small ? 1 : 4)
            }
            .contentShape(Rectangle())
            .accessibilityElement(children: .ignore)
            .accessibilityLabel((item.accessibilityText.isEmpty ? item.title : item.accessibilityText) +
                                ", " + item.dateTime + (item.favorite ? ", Favorite" : ""))
            .accessibilityAddTraits(selected ? .isSelected : [])
    }

    /// Keep a square hit area for range selection. In Aspect Ratio Grid the
    /// clipping mask and badges belong to the picture, including saved trims.
    private var mediaAspect: CGFloat {
        guard !square, item.width > 0, item.height > 0 else { return 1 }
        let source = CGSize(width: item.width, height: item.height)
        let crop = item.edit.cropTransform
        let bounds = crop.imageRect(in: crop.canvas(for: source))
        return bounds.height > 0 && bounds.width > 0 ? bounds.width / bounds.height : 1
    }

    private var tile: some View {
        Color.clear.aspectRatio(mediaAspect, contentMode: .fit)
            .overlay {
                Thumbnail(item: item, size: small ? 220 : detailed ? 1200 : 512, mode: square ? .fill : .fit)
                    .overlay { if selected { Color.white.opacity(0.26) } }
            }
            .overlay(alignment: .bottom) {
                if badges && !small && (item.favorite || item.isVideo || item.deletedAt != nil || item.rating > 0) {
                    HStack(spacing: 2) {
                        if item.favorite { Image(systemName: "heart.fill") }
                        if item.rating > 0 { Image(systemName: "star.fill"); Text("\(item.rating)") }
                        Spacer(minLength: 1)
                        if item.deletedAt != nil { Text("\(item.timeRemaining) days") }
                        else if item.isVideo { Text(item.displayDuration.playbackLabel).monospacedDigit() }
                    }
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 6).padding(.bottom, 5).padding(.top, 12)
                    .background(LinearGradient(colors: [.clear, .black.opacity(0.4)], startPoint: .top, endPoint: .bottom))
                }
            }
            .overlay(alignment: .bottomTrailing) {
                if choosing && selected {
                    Image(systemName: "checkmark.circle.fill").symbolRenderingMode(.palette)
                        .foregroundStyle(.white, .blue).font(.system(size: small ? 15 : 21))
                        .background(Circle().fill(.white).padding(-0.8))
                        .padding(small ? 3 : 7).shadow(radius: 1)
                }
            }
            .clipShape(.rect(cornerRadius: small ? 1 : square ? 2.5 : 7))
    }
}

struct GridContent: View {
    @Environment(Library.self) private var library
    let rows: [Photo]
    let actions: PhotoActions
    let namespace: Namespace.ID
    var columns = 3
    var square = true
    private var gap: CGFloat { LibraryViewport.gap(columns) }
    @State private var dragStart: Int?
    @State private var priorSelection = Set<String>()
    @State private var adding = true
    var body: some View {
        let layout = Array(repeating: GridItem(.flexible(minimum: 1), spacing: gap), count: columns)
        LazyVGrid(columns: layout, spacing: gap) {
            ForEach(rows) { item in
                Button {
                    if actions.selectionMode { actions.select(item) }
                    else { actions.showViewer(item, in: rows) }
                } label: {
                    PhotoCell(item: item, choosing: actions.selectionMode, selected: actions.chosen.contains(item.id),
                              square: square, badges: library.state.showBadges, small: columns > 5, detailed: columns == 1)
                }
                .buttonStyle(.plain)
                .matchedTransitionSource(id: item.id, in: namespace)
                .accessibilityIdentifier("photo.\(item.id)")
                .contextMenu {
                    if !actions.selectionMode {
                        MoreMenu(actions: actions, items: [item], showFavorite: true, context: true)
                    }
                } preview: {
                    Thumbnail(item: item, size: 1200, mode: .fit)
                        .aspectRatio(CGFloat(item.width) / CGFloat(max(1, item.height)), contentMode: .fit)
                        .frame(maxWidth: 360, maxHeight: 490)
                }
                .id(item.id)
            }
        }
        .background {
            GeometryReader { geo in
                Color.clear.preference(key: WidthPreference.self, value: geo.size.width)
            }
        }
        .onPreferenceChange(WidthPreference.self) { width = $0 }
        .simultaneousGesture(selectionDrag, isEnabled: actions.selectionMode)
    }
    @State private var width: CGFloat = 0
    private struct WidthPreference: PreferenceKey {
        static let defaultValue: CGFloat = 0
        static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = nextValue() }
    }

    private func index(_ point: CGPoint) -> Int? {
        guard width > 0, point.x >= 0, point.y >= 0 else { return nil }
        let stride = (width + gap) / CGFloat(columns)
        let index = Int(point.y / stride) * columns + min(columns - 1, Int(point.x / stride))
        return rows.indices.contains(index) ? index : nil
    }

    private var selectionDrag: some Gesture {
        DragGesture(minimumDistance: 12).onChanged { gesture in
            if dragStart == nil, abs(gesture.translation.width) >= abs(gesture.translation.height),
               let first = index(gesture.startLocation) {
                dragStart = first
                priorSelection = actions.chosen
                adding = !priorSelection.contains(rows[first].id)
            }
            guard let first = dragStart, let end = index(gesture.location), rows.indices.contains(first) else { return }
            let range = rows[min(first, end)...max(first, end)].map(\.id)
            actions.chosen = adding ? priorSelection.union(range) : priorSelection.subtracting(range)
        }.onEnded { _ in dragStart = nil; priorSelection = [] }
    }
}

struct SelectionControls: View {
    @Environment(Library.self) private var library
    @Bindable var actions: PhotoActions
    let rows: [Photo]
    @State private var reviewed = Set<String>()
    var body: some View {
        let selected = rows.filter { actions.chosen.contains($0.id) }
        HStack {
            if actions.scope == .trash {
                Button(selected.isEmpty ? "Recover All" : "Recover") {
                    library.recover(Set((selected.isEmpty ? rows : selected).map(\.id)))
                    actions.clear()
                }
                .buttonStyle(.glass).controlSize(.large)
                Spacer()
                TrashButton(items: selected.isEmpty ? rows : selected, permanent: true,
                            label: selected.isEmpty ? "Delete All" : "Delete") { actions.clear() }
            } else {
                CircleControl("Share", "square.and.arrow.up", size: 48) { actions.share(selected, library: library) }
                    .disabled(selected.isEmpty)
                Spacer()
                Button {
                    if !selected.isEmpty {
                        reviewed = Set(selected.map(\.id))
                        actions.showSelected = true
                    }
                } label: {
                    Text(selected.isEmpty ? "Select Items" : "\(selected.summary) Selected")
                        .font(.subheadline.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.75)
                        .padding(.horizontal, 15).frame(height: 48)
                        .glassEffect(.regular.interactive(), in: .capsule)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("selection.show")
                .accessibilityHint(selected.isEmpty ? "Tap a photo or video to select it" : "Reviews selected items")
                .disabled(selected.isEmpty)
                Spacer()
                TrashButton(items: selected) { actions.clear() }
            }
        }
        .padding(.horizontal, 28).padding(.bottom, 7)
        .sheet(isPresented: $actions.showSelected) {
            SelectionReview(items: rows.filter { reviewed.contains($0.id) }, chosen: $actions.chosen)
        }
    }
}

struct SelectionReview: View {
    let items: [Photo]
    @Binding var chosen: Set<String>
    @Environment(\.dismiss) private var dismiss
    @State private var preview = false
    @State private var focused = ""
    var body: some View {
        NavigationStack {
            Group {
                if preview {
                    ZStack(alignment: .bottom) {
                        TabView(selection: $focused) {
                            ForEach(items) { item in
                                Button { toggle(item.id) } label: {
                                    Color.clear
                                        .aspectRatio(CGFloat(item.width) / CGFloat(max(1, item.height)), contentMode: .fit)
                                        .overlay { Thumbnail(item: item, size: 1600, mode: .fit) }
                                        .overlay(alignment: .bottomTrailing) {
                                            Image(systemName: chosen.contains(item.id) ? "checkmark.circle.fill" : "circle")
                                                .symbolRenderingMode(.palette).foregroundStyle(.white, .blue)
                                                .font(.title2).shadow(radius: 2).padding(10)
                                        }
                                        .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel(item.title)
                                .accessibilityAddTraits(chosen.contains(item.id) ? .isSelected : [])
                                .accessibilityIdentifier("review.preview." + item.id)
                                .tag(item.id)
                            }
                        }.tabViewStyle(.page(indexDisplayMode: .never))
                        Filmstrip(items: items, focused: $focused).padding(.bottom, 15)
                    }
                } else {
                    ScrollView {
                        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 1.6), count: 3), spacing: 1.6) {
                            ForEach(items) { item in
                                Button { toggle(item.id) } label: {
                                    PhotoCell(item: item, choosing: true, selected: chosen.contains(item.id))
                                }.buttonStyle(.plain)
                            }
                        }
                    }
                }
            }
            .navigationTitle(preview ? "" : "\(items.filter { chosen.contains($0.id) }.summary) Selected")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(preview ? "Grid" : "Preview", systemImage: preview ? "chevron.left" : "rectangle.grid.1x2") {
                        if !items.contains(where: { $0.id == focused }) { focused = items.first?.id ?? "" }
                        preview.toggle()
                    }.accessibilityIdentifier("review.mode")
                }
                if preview, let selected = items.first(where: { $0.id == focused }) {
                    ToolbarItem(placement: .principal) {
                        VStack(spacing: 1) {
                            Text(selected.dateLabel).font(.subheadline.weight(.semibold))
                            Text(selected.clockTime).font(.caption)
                        }.frame(minWidth: 150).padding(.vertical, 4)
                            .glassEffect(.regular, in: .capsule)
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(role: .confirm) { dismiss() }.accessibilityIdentifier("review.done")
                }
                ToolbarItem(placement: .bottomBar) {
                    Button(chosen.isEmpty ? "Select All" : "Deselect All") {
                        chosen = chosen.isEmpty ? Set(items.map(\.id)) : []
                    }.accessibilityIdentifier("review.all")
                }
            }
        }
    }
    private func toggle(_ id: String) { if !chosen.insert(id).inserted { chosen.remove(id) } }
}

struct SelectButtons: View {
    @Bindable var actions: PhotoActions
    let rows: [Photo]
    var filter: Binding<Set<Folder>>?
    var canSelectAll = false
    var onZoom: ((Int) -> Void)? = nil
    var body: some View {
        HStack(spacing: 12) {
            if actions.selectionMode {
                if canSelectAll {
                    Button(actions.chosen.count == rows.count ? "Deselect All" : "Select All") {
                        actions.chosen = actions.chosen.count == rows.count ? [] : Set(rows.map(\.id))
                    }
                    .font(.body.weight(.medium)).padding(.horizontal, 15).frame(height: 44)
                    .glassEffect(.regular.interactive(), in: .capsule)
                }
                HStack(spacing: 8) {
                    if let filter { SortMenu(filters: filter, onZoom: onZoom).frame(width: 44, height: 44) }
                    Menu {
                        MoreMenu(actions: actions, items: rows.filter { actions.chosen.contains($0.id) }, showFavorite: true)
                    } label: {
                        Image(systemName: "ellipsis").font(.system(size: 19, weight: .semibold))
                            .frame(width: 44, height: 44).contentShape(Circle())
                    }
                    .accessibilityLabel("More").accessibilityIdentifier("selection.more")
                    .disabled(actions.chosen.isEmpty)
                }.padding(.horizontal, 1).glassEffect(.regular.interactive(), in: .capsule)
                CircleControl("Cancel", "xmark") { withAnimation { actions.clear() } }
                    .accessibilityIdentifier("selection.cancel")
            } else {
                if let filter { SortMenu(filters: filter, onZoom: onZoom).frame(width: 44, height: 44)
                    .glassEffect(.regular.interactive(), in: .circle) }
                Button {
                    withAnimation(.snappy) { actions.selectionMode = true }
                } label: {
                    Text("Select").font(.body.weight(.medium)).padding(.horizontal, 16).frame(minWidth: 81, minHeight: 44)
                        .glassEffect(.regular.interactive(), in: .capsule)
                }
                .disabled(rows.isEmpty)
                .accessibilityIdentifier("grid.select")
            }
        }.buttonStyle(.plain)
    }
}

struct SortMenu: View {
    @Environment(Library.self) private var library
    @Binding var filters: Set<Folder>
    var onZoom: ((Int) -> Void)? = nil
    private func preference<T>(_ key: WritableKeyPath<LibraryState, T>) -> Binding<T> {
        Binding(get: { library.state[keyPath: key] }, set: { value in library.change { $0[keyPath: key] = value } })
    }
    var body: some View {
        Menu {
            Picker("Sort", selection: preference(\.sortAdded)) {
                Label("Added", systemImage: "clock.arrow.circlepath").tag(true)
                Label("Captured", systemImage: "camera").tag(false)
            }
            .pickerStyle(.palette)
            Section("Filter:") {
                Button("All Items", systemImage: "square.grid.3x3") { filters = [] }
                ForEach([Folder.favorites, .edited, .imports, .rated, .noAlbum]) { folder in toggle(folder) }
                Menu("Media Types", systemImage: "photo.stack") {
                    ForEach([Folder.photos, .videos, .screenshots, .portraits, .panorama]) { folder in toggle(folder) }
                }
            }
            if !filters.isEmpty {
                Section { Button("Remove Filter", systemImage: "minus.circle") { filters = [] } }
            }
            Section {
                Menu("View Options") {
                    Button("Zoom In", systemImage: "plus.magnifyingglass") { zoom(inward: true) }
                        .disabled(library.state.columns == 1)
                    Button("Zoom Out", systemImage: "minus.magnifyingglass") { zoom(inward: false) }
                        .disabled(library.state.columns == 9)
                    Button(library.state.squareGrid ? "Aspect Ratio Grid" : "Square Photo Grid",
                           systemImage: library.state.squareGrid ? "aspectratio" : "square.grid.3x3") {
                        library.change { $0.squareGrid.toggle() }
                    }
                    Section("Show:") {
                        Toggle(isOn: preference(\.showScreenshots)) {
                            Label("Screenshots", systemImage: "camera.viewfinder")
                        }
                        Toggle(isOn: preference(\.showBadges)) {
                            Label("Badges", systemImage: "heart.circle")
                        }
                    }
                }
            }
        } label: {
            ZStack {
                if let active = filters.sorted(by: { $0.rawValue < $1.rawValue }).first {
                    Circle().fill(Color.accentColor).frame(width: 34, height: 34)
                    Image(systemName: active.symbol).symbolVariant(.fill).font(.system(size: 18)).foregroundStyle(.white)
                } else {
                    Image(systemName: "line.3.horizontal.decrease").font(.system(size: 19, weight: .medium))
                }
            }.frame(width: 44, height: 44).contentShape(Circle())
        }
        .menuActionDismissBehavior(.disabled)
        .accessibilityLabel("Sort and Filter")
        .accessibilityValue(library.state.columns == 1 ? "1 column" : String(library.state.columns) + " columns")
        .accessibilityIdentifier("sortFilterButton")
    }
    private func toggle(_ folder: Folder) -> some View {
        Toggle(isOn: Binding(get: { filters.contains(folder) }, set: { active in
            if active {
                if folder == .videos { filters.remove(.photos) }
                if folder == .photos { filters.remove(.videos) }
                filters.insert(folder)
            } else { filters.remove(folder) }
        })) {
            Label(folder.rawValue, systemImage: folder.symbol)
        }
    }
    private func zoom(inward: Bool) {
        let next = LibraryViewport.adjacent(to: library.state.columns, inward: inward)
        if let onZoom { onZoom(next) }
        else { _ = withAnimation(.smooth) { library.change { $0.columns = next } } }
    }
}

extension Library {
    func filtered(_ rows: [Photo], by filters: Set<Folder>) -> [Photo] {
        var allowed = Set(rows.map(\.id))
        for filter in filters { allowed.formIntersection(items(filter).map(\.id)) }
        return rows.filter { allowed.contains($0.id) && (state.showScreenshots || !$0.isScreenshot || filters.contains(.screenshots)) }
    }
}
