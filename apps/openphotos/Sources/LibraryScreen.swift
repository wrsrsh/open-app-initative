import SwiftUI

private enum Period: String, CaseIterable, Identifiable {
    case years = "Years", months = "Months", all = "All"
    var id: Self { self }
}

struct LibraryScreen: View {
    @Environment(Library.self) private var library
    @Binding var tab: PhotosTab
    let resetScroll: Int
    @State private var actions = PhotoActions()
    @State private var filters: Set<Folder> = []
    @State private var period = Period.all
    @State private var collapsed = false
    @State private var overMedia = false
    @State private var rowIndex = 0
    @State private var lastTarget: String?
    private final class ViewportCache {
        var geometry: LibraryViewport?
        var nearEnd = true
    }

    private struct ZoomRequest {
        let id: String
        let columns: Int
        let target: LibraryViewport.Destination
    }

    @State private var viewport = ViewportCache()
    @State private var pendingZoom: ZoomRequest?
    @State private var browsingGrid = false
    @Namespace private var namespace
    private var rows: [Photo] { library.filtered(library.visible, by: filters) }
    var body: some View {
        let items = rows
        let suppressTabs = collapsed || actions.selectionMode || period != .all
        GeometryReader { bounds in
            ZStack {
                if items.isEmpty {
                    empty
                } else if period == .all {
                    grid(items, width: bounds.size.width, safeTop: bounds.safeAreaInsets.top)
                } else {
                    PeriodGrid(items: items, viewport: bounds.size, period: $period, lastTarget: $lastTarget)
                        .id(period)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .overlay(alignment: .top) {
                if period == .all {
                    header(items: items, top: bounds.safeAreaInsets.top)
                }
            }
            .overlay(alignment: .bottom) {
                if actions.selectionMode {
                    SelectionControls(actions: actions, rows: items)
                        .padding(.bottom, bounds.safeAreaInsets.bottom)
                } else if collapsed || period != .all {
                    periodBar.padding(.bottom, bounds.safeAreaInsets.bottom + 7)
                }
            }
            .ignoresSafeArea()
        }
        .toolbarVisibility(suppressTabs ? .hidden : .visible, for: .tabBar)
        .photoActions(actions, in: namespace)
        .onChange(of: filters) { _, _ in
            actions.chosen.formIntersection(rows.map(\.id))
            collapsed = false
            pendingZoom = nil
            overMedia = false
        }
        .onChange(of: actions.selectionMode) { _, selecting in
            if selecting { collapsed = false }
        }
        .onChange(of: items.isEmpty) { _, empty in
            if empty { actions.clear(); collapsed = false; overMedia = false }
        }
    }

    @ViewBuilder private var empty: some View {
        if filters.isEmpty {
            VStack(spacing: 10) {
                Text("No Photos or Videos").font(.title2.bold())
                PhotoImportButton()
                Button("Try Three Example Photos") {library.addExamples(limit:3)}
                    .font(.footnote.weight(.medium)).accessibilityIdentifier("library.examples")
            }
        } else {
            Button("Remove Filter") { filters = [] }
        }
    }

    private func grid(_ items: [Photo], width: CGFloat, safeTop: CGFloat) -> some View {
        let columns = library.state.columns
        let bottom: CGFloat = actions.selectionMode ? 33 : 81
        return ScrollViewReader { proxy in
            ScrollView {
                GridContent(rows: items, actions: actions, namespace: namespace,
                            columns: columns, square: library.state.squareGrid)
                    .padding(.top, safeTop + 74)
                    .padding(.bottom, bottom).id("begin")
                Color.clear.frame(height: 0).id("end").padding(.top, -8)
            }
            .scrollIndicators(.hidden)
            .accessibilityIdentifier("library.grid")
            .defaultScrollAnchor(.bottom, for: .initialOffset)
            .defaultScrollAnchor(.top, for: .alignment)
            .onScrollGeometryChange(for: Position.self) { geo in
                let offset = geo.contentOffset.y + geo.contentInsets.top
                let distance = geo.contentSize.height - offset - geo.containerSize.height
                let snapshot = LibraryViewport(width: width, height: geo.containerSize.height, offset: offset,
                                               header: safeTop + 74, columns: columns, count: items.count)
                return Position(isOverMedia: offset > 82, away: distance > 72, geometry: snapshot)
            } action: { _, next in
                viewport.geometry = next.geometry
                viewport.nearEnd = !next.away
                if overMedia != next.isOverMedia { overMedia = next.isOverMedia }
                if rowIndex != next.geometry.leadingRow { rowIndex = next.geometry.leadingRow }
                // A programmatic return from Months first lays out at the
                // newest row, then scrolls to the chosen day. Keep the scale
                // selector available throughout that two-step transition.
                if !actions.selectionMode && browsingGrid && next.away != collapsed {
                    withAnimation(.snappy(duration: 0.23)) { collapsed = next.away }
                }
            }
            .onScrollPhaseChange { _, phase in
                if phase == .interacting { browsingGrid = true }
                else if phase == .idle { browsingGrid = false }
            }
            .onAppear {
                browsingGrid = false
                if let lastTarget {
                    Task { @MainActor in
                        await Task.yield()
                        proxy.scrollTo(lastTarget, anchor: .center)
                        self.lastTarget = nil
                    }
                }
            }
            .onChange(of: resetScroll) { _, _ in
                withAnimation { proxy.scrollTo("end", anchor: .bottom); collapsed = false }
            }
            .onChange(of: actions.selectionMode) { _, _ in
                if viewport.nearEnd { withAnimation { proxy.scrollTo("end", anchor: .bottom) } }
            }
            .onChange(of: columns) { _, updated in
                guard let request = pendingZoom, request.columns == updated else { return }
                pendingZoom = nil
                Task { @MainActor in
                    await Task.yield()
                    guard library.state.columns == updated else { return }
                    if request.target.start { proxy.scrollTo("begin", anchor: .top) }
                    else {
                        let anchor = UnitPoint(x: 0.5, y: request.target.anchorY)
                        proxy.scrollTo(request.id, anchor: anchor)
                    }
                }
            }
            .simultaneousGesture(MagnifyGesture().onEnded { value in
                guard !actions.selectionMode, value.magnification > 1.2 || value.magnification < 0.83 else { return }
                let next = LibraryViewport.adjacent(to: columns, inward: value.magnification > 1)
                let pinch = CGPoint(x: value.startAnchor.x, y: value.startAnchor.y)
                zoom(items, to: next, pinch: pinch)
            })
        }
    }

    private func zoom(_ items: [Photo], to columns: Int, pinch: CGPoint? = nil) {
        guard columns != library.state.columns else { return }
        if let place = viewport.geometry?.zoom(to: columns, pinch: pinch), items.indices.contains(place.index) {
            pendingZoom = ZoomRequest(id: items[place.index].id, columns: columns, target: place)
        } else { pendingZoom = nil }
        if !library.change({ $0.columns = columns }) { pendingZoom = nil }
    }

    private struct Position: Equatable {
        let isOverMedia: Bool
        let away: Bool
        let geometry: LibraryViewport
    }

    private func header(items: [Photo], top: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .center, spacing: 0) {
                Text("Library").font(.largeTitle.bold()).lineLimit(1).minimumScaleFactor(0.68)
                Spacer(minLength: 4)
                if !items.isEmpty || !filters.isEmpty {
                    SelectButtons(actions: actions, rows: items, filter: $filters,
                                  onZoom: { zoom(items, to: $0) })
                }
            }
            Text(subtitle(items)).font(.subheadline.bold()).offset(y: -2)
        }
        .padding(.horizontal, 16)
        .padding(.top, top)
        .padding(.bottom, 25)
        .background {
            if overMedia && !items.isEmpty {
                ZStack {
                    Rectangle().fill(.ultraThinMaterial).opacity(0.28)
                    Color.black.opacity(0.53)
                }.mask(LinearGradient(stops: [.init(color: .white, location: 0),
                                              .init(color: .white.opacity(0.78), location: 0.62),
                                              .init(color: .clear, location: 1)], startPoint: .top, endPoint: .bottom))
                    .allowsHitTesting(false)
            }
        }
        .environment(\.colorScheme, overMedia && !items.isEmpty ? .dark : systemScheme)
    }
    @Environment(\.colorScheme) private var systemScheme
    private func subtitle(_ items: [Photo]) -> String {
        if (collapsed || library.state.columns == 1) && !items.isEmpty {
            return items[min(items.count - 1, rowIndex * library.state.columns)].format(.dateTime.month(.abbreviated).day().year())
        }
        return items.summary
    }
    private var periodBar: some View {
        HStack(spacing: 14) {
            CircleControl("Library", "photo.fill.on.rectangle.fill", size: 48) {
                withAnimation(.snappy) { collapsed = false; period = .all }
            }
            Picker("Time Scale", selection: Binding(get: { period }, set: { next in
                let current = rows
                if period == .all && !current.isEmpty {
                    let index = min(current.count - 1, rowIndex * library.state.columns)
                    lastTarget = current[index].id
                }
                withAnimation(.snappy) { period = next }
            })) {
                ForEach(Period.allCases) { scale in Text(scale.rawValue).tag(scale) }
            }
            .pickerStyle(.segmented)
            .accessibilityIdentifier("library.period")
            .padding(6).frame(maxWidth: 225, minHeight: 48)
            .glassEffect(.regular, in: .capsule)
            CircleControl("Search", "magnifyingglass", size: 48) {
                collapsed = false
                period = .all
                tab = .search
            }
        }.padding(.horizontal, 28)
            .environment(\.colorScheme, (overMedia || period != .all) ? .dark : systemScheme)
    }
}

private struct PeriodGrid: View {
    @Environment(Library.self) private var library
    let items: [Photo]
    let viewport: CGSize
    @Binding var period: Period
    @Binding var lastTarget: String?
    @State private var changing: CoverSelection?
    @State private var reached = Set<Date>()
    @State private var browsing = false
    // First estimate the offset from the repeated card heights. This brings
    // the previous month to the top before the lazy stack resolves its IDs.
    @State private var restored = false
    @State private var visibleDate: Date?

    private func anchor(_ date: Date?, in dates: [Date], isYear: Bool) -> UnitPoint {
        guard let date, let index = dates.firstIndex(of: date), dates.count > 1 else { return .bottom }
        if isYear && dates.count - index <= 3 { return .bottom }
        if !isYear {
            let step = max(0, viewport.width - 40) / 1.5 + 26 + 9 + 30
            let length = 70 + CGFloat(dates.count) * step - 30 + 52
            let available = max(1, length - viewport.height)
            return UnitPoint(x: 0.5, y: min(1, CGFloat(index) * step / available))
        }
        return UnitPoint(x: 0.5, y: CGFloat(index) / CGFloat(dates.count - 1))
    }

    private struct CoverSelection: Identifiable {
        let id: String
        let photos: [Photo]
        let current: String
    }

    var body: some View {
        let isYear = period == .years
        let groups = Dictionary(grouping: items) { $0.periodStart(yearOnly: isYear) }
        let dates = groups.keys.sorted()
        let destination = items.first { $0.id == lastTarget }?.periodStart(yearOnly: isYear)
        let initial = anchor(destination, in: dates, isYear: isYear)
        ZStack {
            if let last = items.last {
                Color.clear
                    .overlay { Thumbnail(item: last, size: 160).blur(radius: 48).opacity(0.18) }
                    .clipped().ignoresSafeArea().allowsHitTesting(false)
            }
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 30) {
                    ForEach(dates, id: \.self) { date in
                        if let group = groups[date], let photo = representative(group, isYear: isYear) {
                            tile(date, photo: photo, group: group, isYear: isYear).id(date)
                        }
                    }
                }
                .scrollTargetLayout()
                .padding(.horizontal, 20).padding(.top, 70).padding(.bottom, 52)
            }
            .defaultScrollAnchor(initial, for: .initialOffset)
            .scrollPosition(id: $visibleDate, anchor: UnitPoint(x: 0.5, y: isYear ? 0.24 : 0.12))
            .defaultScrollAnchor(.top, for: .alignment)
            .accessibilityIdentifier("period.grid")
            .onScrollTargetVisibilityChange(idType: Date.self, threshold: 0.55) { visible in
                reached = Set(visible)
                guard !restored, !visible.isEmpty else { return }
                restored = true
                if !browsing, let destination, !reached.contains(destination) {
                    visibleDate = destination
                }
            }
            .onScrollPhaseChange { _, phase in
                if phase == .interacting { browsing = true }
                if phase == .idle && browsing {
                    browsing = false
                    if let date = reached.min(), let group = groups[date] {
                        lastTarget = representative(group, isYear: isYear)?.id
                    }
                }
            }
        }
        .sheet(item: $changing) { choice in
            NavigationStack {
                ScrollView {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 3), count: 3), spacing: 3) {
                        ForEach(choice.photos) { photo in
                            Button {
                                assignCover(photo.id, key: choice.id)
                            } label: {
                                PhotoCell(item: photo, choosing: true, selected: photo.id == choice.current)
                            }.buttonStyle(.plain)
                                .accessibilityIdentifier("cover.choose.\(photo.id)")
                        }
                    }
                }
                .navigationTitle("Choose Cover Photo").navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button(role: .cancel) { changing = nil }.accessibilityIdentifier("cover.cancel")
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Automatic") { assignCover(nil, key: choice.id) }
                            .accessibilityIdentifier("cover.automatic")
                    }
                }
            }
        }
    }

    private func tile(_ date: Date, photo: Photo, group: [Photo], isYear: Bool) -> some View {
        let key = coverKey(date, isYear: isYear)
        return Button {
            withAnimation(.snappy) {
                lastTarget = photo.id
                period = isYear ? .months : .all
            }
        } label: {
            VStack(alignment: .leading, spacing: 9) {
                if !isYear {
                    Text(date.formatted(.dateTime.month(.abbreviated).year())).font(.title2.bold())
                }
                Color.clear.aspectRatio(isYear ? 4/3 : 1.5, contentMode: .fit)
                    .overlay { Thumbnail(item: photo, size: 1120) }
                    .overlay {
                        LinearGradient(colors: [.black.opacity(0.32), .clear, .clear], startPoint: .top, endPoint: .bottom)
                    }
                    .overlay(alignment: .topLeading) {
                        Text(isYear ? date.formatted(.dateTime.year()) : photo.format(.dateTime.day()))
                            .font(isYear ? .title2.bold() : .body.weight(.semibold))
                            .foregroundStyle(.white).padding(isYear ? 20 : 12)
                    }
                    .clipShape(.rect(cornerRadius: 11)).shadow(color: .black.opacity(0.1), radius: 15, y: 5)
            }.contentShape(Rectangle())
        }.buttonStyle(.plain)
            .accessibilityValue(photo.title)
            .accessibilityIdentifier("period.\(key)")
            .contextMenu {
                Button("Choose Cover Photo", systemImage: "photo") {
                    changing = CoverSelection(id: key, photos: group, current: photo.id)
                }.accessibilityIdentifier("period.cover")
            }
    }

    private func assignCover(_ id: String?, key: String) {
        if library.change({ state in
            var choices = state.calendarCovers ?? [:]
            choices[key] = id
            state.calendarCovers = choices.isEmpty ? nil : choices
        }) { changing = nil }
    }

    private func coverKey(_ date: Date, isYear: Bool) -> String {
        let parts = Calendar.current.dateComponents([.era, .year, .month], from: date)
        let year = "\(parts.era ?? 1).\(parts.year ?? 0)"
        return isYear ? "year.\(year)" : "month.\(year).\(parts.month ?? 0)"
    }

    private func representative(_ group: [Photo], isYear: Bool) -> Photo? {
        guard let first = group.first else { return nil }
        let key = coverKey(first.periodStart(yearOnly: isYear), isYear: isYear)
        // Only allow covers inside the visible, filtered group. A previous choice
        // may have been hidden, removed or moved into a different month.
        if let choice = library.state.calendarCovers?[key],
           let selected = group.first(where: { $0.id == choice }) { return selected }
        let eligible = group.filter { !$0.isScreenshot && !$0.isVideo }
        if let favorite = eligible.first(where: \.favorite) { return favorite }
        if let editorial = eligible.first(where: { isYear ? $0.sample?.yearCover == true : $0.sample?.monthCover == true }) {
            return editorial
        }
        return eligible.isEmpty ? first : eligible[isYear ? (eligible.count * 2 / 3) : 0]
    }
}
