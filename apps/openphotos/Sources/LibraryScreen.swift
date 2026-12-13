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
    @State private var lockAtBottom = true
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
                    PeriodGrid(items: items, period: $period, lastTarget: $lastTarget)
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
            lockAtBottom = true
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
        let stride = (width + (columns > 5 ? 1 : 5.0 / 3)) / CGFloat(columns)
        let count = (items.count + columns - 1) / columns
        let bottom: CGFloat = actions.selectionMode ? 33 : 81
        return ScrollViewReader { proxy in
            ScrollView {
                GridContent(rows: items, actions: actions, namespace: namespace,
                            columns: columns, square: library.state.squareGrid)
                    .padding(.top, safeTop + 74)
                    .padding(.bottom, bottom)
                Color.clear.frame(height: 0).id("end").padding(.top, -8)
            }
            .scrollIndicators(.hidden)
            .accessibilityIdentifier("library.grid")
            .defaultScrollAnchor(.bottom)
            .defaultScrollAnchor(.top, for: .alignment)
            .onScrollGeometryChange(for: Position.self) { geo in
                let offset = geo.contentOffset.y + geo.contentInsets.top
                let distance = geo.contentSize.height - offset - geo.containerSize.height
                return Position(isOverMedia: offset > 82, away: distance > 72,
                                index: max(0, min(count - 1, Int((offset + 60) / stride))))
            } action: { _, next in
                overMedia = next.isOverMedia
                rowIndex = next.index
                if !actions.selectionMode && !lockAtBottom && next.away != collapsed {
                    withAnimation(.snappy(duration: 0.23)) { collapsed = next.away }
                }
                if !next.away { lockAtBottom = false }
            }
            .onAppear {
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
                if !collapsed { withAnimation { proxy.scrollTo("end", anchor: .bottom) } }
            }
            .simultaneousGesture(MagnifyGesture().onEnded { value in
                guard !actions.selectionMode else { return }
                let stops = [1, 2, 3, 5, 9]
                let from = stops.firstIndex(of: columns) ?? 2
                let next = value.magnification > 1.2 ? max(0, from - 1) : value.magnification < 0.83 ? min(4, from + 1) : from
                guard next != from else { return }
                let key = items[min(items.count - 1, (rowIndex + 1) * columns)].id
                withAnimation(.snappy) {
                    library.change { $0.columns = stops[next] }
                    proxy.scrollTo(key, anchor: .center)
                }
            })
        }
    }

    private struct Position: Equatable {
        let isOverMedia: Bool
        let away: Bool
        let index: Int
    }

    private func header(items: [Photo], top: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .center, spacing: 0) {
                Text("Library").font(.largeTitle.bold()).lineLimit(1).minimumScaleFactor(0.68)
                Spacer(minLength: 4)
                if !items.isEmpty || !filters.isEmpty {
                    SelectButtons(actions: actions, rows: items, filter: $filters)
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
        if collapsed && !items.isEmpty {
            return items[min(items.count - 1, rowIndex * library.state.columns)].format(.dateTime.month(.abbreviated).day().year())
        }
        return items.summary
    }
    private var periodBar: some View {
        HStack(spacing: 14) {
            CircleControl("Library", "photo.fill.on.rectangle.fill", size: 48) {
                withAnimation(.snappy) { collapsed = false; period = .all }
            }
            Picker("Time Scale", selection: $period.animation(.snappy)) {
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
    }
}

private struct PeriodGrid: View {
    let items: [Photo]
    @Binding var period: Period
    @Binding var lastTarget: String?

    var body: some View {
        let isYear = period == .years
        let groups = Dictionary(grouping: items) { item -> Date in
            item.periodStart(yearOnly: isYear)
        }
        ZStack {
            if let last = items.last {
                Color.clear
                    .overlay { Thumbnail(item: last, size: 160).blur(radius: 48).opacity(0.18) }
                    .clipped().ignoresSafeArea().allowsHitTesting(false)
            }
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 30) {
                        ForEach(groups.keys.sorted(), id: \.self) { date in
                            if let group = groups[date], let photo = representative(group, isYear: isYear) {
                                Button {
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
                                    }
                                }.buttonStyle(.plain).id(date)
                            }
                        }
                    }
                    .padding(.horizontal, 20).padding(.top, 82).padding(.bottom, 58)
                }
                .defaultScrollAnchor(.bottom)
                .onChange(of: period) { _, scale in
                    if scale == .months, let key = lastTarget, let item = items.first(where: { $0.id == key }) {
                        proxy.scrollTo(item.periodStart(yearOnly: false), anchor: .center)
                    }
                }
            }
        }
    }

    private func representative(_ group: [Photo], isYear: Bool) -> Photo? {
        let eligible = group.filter { !$0.isScreenshot && !$0.isVideo }
        if let first = eligible.first(where: \.favorite) { return first }
        if eligible.isEmpty { return group.first }
        return eligible[isYear ? (eligible.count * 2 / 3) : 0]
    }
}
