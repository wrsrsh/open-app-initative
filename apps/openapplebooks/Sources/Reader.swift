import SwiftUI

/// Browsing stays in portrait. A reflowable reader can rotate until a user locks it.
@MainActor final class BooksRotation: NSObject, UIApplicationDelegate {
    private static var allowed: UIInterfaceOrientationMask = .portrait

    func application(_ application: UIApplication, supportedInterfaceOrientationsFor window: UIWindow?) -> UIInterfaceOrientationMask {
        Self.allowed
    }

    static func set(_ value: UIInterfaceOrientationMask, failed: @escaping () -> Void = {}) {
        allowed = value
        guard let scene = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first(where: { $0.activationState == .foregroundActive }) else { return }
        for window in scene.windows where window.isKeyWindow {
            var controller = window.rootViewController
            while let visible = controller {
                visible.setNeedsUpdateOfSupportedInterfaceOrientations()
                controller = visible.presentedViewController
            }
        }
        if value == .portrait { scene.requestGeometryUpdate(.iOS(interfaceOrientations: value)) { _ in failed() } }
    }
}

struct ReadingLayout: Hashable {
    let size: CGSize
    let settings: ReaderPreferences
    let sample: Bool

    init(size: CGSize, settings: ReaderPreferences, sample: Bool) {
        self.size = size
        // Luminance, gestures and appearance don't change any line break.
        var typography = settings
        typography.mode = .system
        typography.turn = .curl
        typography.brightness = 1
        typography.bothMargins = false
        typography.guideDimming = 0.85
        self.settings = typography
        self.sample = sample
    }
}

struct ReaderView: View {
    @Environment(Bookshelf.self) private var shelf
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var system
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let book: Book
    @State private var pages = Pagination()
    @State private var publication: Publication?
    @State private var index = 0
    // Printed page numbers change when the window or typography changes.
    // Keep the return point in the same UTF-16 coordinate space as search.
    @State private var previousLocation: Int?
    private var previous: Int? {
        guard let previousLocation, !pages.pages.isEmpty else { return nil }
        let target = pages.index(containing: previousLocation)
        return target == index ? nil : target
    }
    @State private var generation = 0
    @State private var busy = true
    @State private var issue: String?
    @State private var showControls = true
    @State private var showMenu = false
    @State private var panel: Panel?
    @State private var guide = false
    @State private var guidePosition = 40.0
    @State private var mark: Annotation?
    @State private var selected: NSRange?
    @State private var finish = false
    @State private var scrollingID: Int?
    @State private var orientationLocked = false
    @State private var chapterProgress = false
    @State private var guideHelp = false
    @State private var titleMessage: String?
    @State private var messageID = 0
    @State private var seekPreview: Double?
    @State private var dimScreen: Bool?
    @State private var jacket = false
    @State private var themeHint = false
    @State private var peeking = false
    @State private var jumping = false
    @State private var railPreview: Int?

    private enum Panel: Int, Identifiable {
        case contents, notes, search, settings
        var id: Int { rawValue }
    }

    private var settings: ReaderPreferences { shelf.data.preferences }
    private var turn: PageTurn { reduceMotion && settings.turn == .curl ? .fade : settings.turn }
    private var dark: Bool {
        if settings.mode == .surroundings, let dimScreen {
            return dimScreen || settings.theme == .quiet
        }
        return settings.dark(system)
    }
    private var paper: Color { dark && settings.theme != .quiet ? Color.black : settings.theme.paper }
    private var foreground: Color { dark ? .white : .black }
    private var reading: ReadingState { shelf.state(book) }
    private var sample: Bool { shelf.isSample(book) }
    private var page: PrintedPage? { pages.pages.indices.contains(index) ? pages.pages[index] : nil }
    private var bookmark: Int? {
        guard let page else { return nil }
        return reading.bookmarks.first { $0 >= page.start && $0 < page.limit }
    }

    var body: some View {
        GeometryReader { frame in
            let bodySize = CGSize(width: max(frame.size.width - settings.sideInset * 2, 65),
                                  height: max(frame.size.height - 92, 120))
            let layout = ReadingLayout(size: bodySize, settings: settings, sample: sample)
            ZStack {
                paper.ignoresSafeArea()
                if let issue {
                    ContentUnavailableView("Couldn’t Open Book", systemImage: "book.closed", description: Text(issue))
                } else if let page, !jacket {
                    pageStack(size: bodySize)
                        .padding(.top, turn == .scroll ? 0 : 47)
                        .padding(.bottom, turn == .scroll ? 0 : 45)
                        .id(generation)
                    if guide { readingGuide(height: bodySize.height) }
                    controls(page: page, width: frame.size.width)
                    if guideHelp {
                        HStack(alignment: .top) {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("Move the Line Guide").font(.headline)
                                Text("Drag the reading band to follow a line. Use the lower-left menu to adjust dimming.").font(.subheadline)
                            }
                            Button("Dismiss", systemImage: "xmark.circle.fill") {
                                guideHelp = false
                                flash("Line Guide On")
                            }.labelStyle(.iconOnly)
                                .accessibilityIdentifier("reader.guideHelp")
                        }
                        .padding(16).glassEffect(in: .rect(cornerRadius: 20))
                        .padding(.top, 128).padding(.horizontal, 31)
                        .frame(maxHeight: .infinity, alignment: .top)
                    }
                    if showMenu {
                        Color.black.opacity(0.001).contentShape(Rectangle()).onTapGesture { toggleMenu() }
                        readingMenu(page: page)
                            .environment(\.colorScheme, dark ? .dark : .light)
                            .padding(.trailing, 16).padding(.bottom, 62)
                            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
                            .transition(.scale(scale: 0.6, anchor: .bottomTrailing).combined(with: .opacity))
                    }
                }
                if peeking, pages.pages.indices.contains(index + 1) {
                    fold(size: bodySize)
                }
                if !jacket || issue != nil {
                    if busy && page == nil { ProgressView("Opening book…") }
                    if page == nil || issue != nil {
                        closeButton.padding(.top, 4).padding(.trailing, 16)
                            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                    }
                }
                sampleIntroduction
                Color.black.opacity(max(0, 1 - settings.brightness) * 0.54).ignoresSafeArea().allowsHitTesting(false)
            }
            .foregroundStyle(foreground)
            .task(id: layout) { await paginate(layout) }
        }
        .ignoresSafeArea(.keyboard, edges: .bottom)
        .statusBarHidden(!showControls)
        .persistentSystemOverlays(showControls ? .visible : .hidden)
        .onAppear {
            BooksRotation.set(orientationLocked ? .portrait : .allButUpsideDown)
            jacket = sample && reading.position == nil
            if let screen = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first(where: { $0.activationState == .foregroundActive })?.screen {
                dimScreen = screen.brightness < 0.32
            }
            updateActivity()
        }
        .onReceive(NotificationCenter.default.publisher(for: UIScreen.brightnessDidChangeNotification)) { change in
            // Use the display's current brightness as a proxy. Never change the device brightness.
            guard let screen = change.object as? UIScreen else { return }
            if screen.brightness < 0.26 { dimScreen = true }
            else if screen.brightness > 0.38 { dimScreen = false }
        }
        .onDisappear {
            if shelf.activeReadingID == book.id { shelf.activeReadingID = nil }
            BooksRotation.set(.portrait)
        }
        .onChange(of: jacket) { _, _ in updateActivity() }
        .onChange(of: panel) { _, _ in updateActivity() }
        .onChange(of: mark) { _, _ in updateActivity() }
        .onChange(of: shelf.today) { before, after in
            if before < shelf.data.minutesGoal * 60, after == shelf.data.minutesGoal * 60 {
                flash("✓ Today’s reading goal achieved", duration: .seconds(4))
                UIAccessibility.post(notification: .announcement, argument: "Today’s reading goal achieved")
            }
        }
        .sheet(item: $panel) { panel in
            switch panel {
            case .contents, .notes:
                ContentsPanel(book: book, pages: pages, index: index, initialNotes: panel == .notes,
                              jump: { go($0, keepPrevious: true) })
            case .search:
                BookSearch(book: book, pages: pages) { target, match in
                    let destination = match.map { pages.index(containing: $0.location) } ?? target
                    go(destination, keepPrevious: true)
                    selected = match
                }
            case .settings:
                ThemePanel(text: page?.text ?? "", updating: busy)
                    .environment(\.colorScheme, dark ? .dark : .light)
                    .presentationDetents([.height(475), .large])
            }
        }
        .sheet(item: $mark) { entry in NoteEditor(book: book, entry: entry) }
        .confirmationDialog(sample ? "End of Sample" : "You’ve reached the end", isPresented: $finish, titleVisibility: .visible) {
            if sample { Button("Get Full Book") { shelf.acquire(book) } }
            else if reading.completed == nil { Button("Mark as Finished") { shelf.toggleFinished(book); dismiss() } }
            Button("Back to Beginning") { go(0, keepPrevious: true) }
            Button("Close Book") { dismiss() }
        }
    }

    @ViewBuilder private var sampleIntroduction: some View {
        if jacket && issue == nil {
            SampleJacket(book: book, paper: paper) {
                themeHint = shelf.data.dismissedReadingHint != true
                jacket = false
            } close: {
                dismiss()
            }
            .environment(\.colorScheme, dark ? .dark : .light)
            .task {
                guard shelf.data.dismissedReadingHint != true else { return }
                let slow = Bookshelf.isStudying && ProcessInfo.processInfo.arguments.contains("-SlowBookNetwork")
                try? await Task.sleep(for: .milliseconds(slow ? 2300 : 850))
                if !Task.isCancelled { themeHint = true }
            }
        }
        if themeHint && issue == nil && (jacket || page != nil) {
            ReaderThemeHint {
                shelf.data.dismissedReadingHint = true
                themeHint = false
            }
            .environment(\.colorScheme, dark ? .dark : .light)
        }
    }

    private func fold(size: CGSize) -> some View {
        ReadingFold(paper: paper, dark: dark, current: index) { number in
            let leaf = pages.pages[number]
            return VStack(spacing: 0) {
                Text(sample ? "Sample" : book.title)
                    .font(.subheadline).foregroundStyle(.secondary).frame(height: 47)
                pageContent(leaf, size: size)
                    .frame(width: size.width, height: size.height, alignment: .top)
                Text(String(number + 1))
                    .font(.subheadline).foregroundStyle(.secondary).frame(height: 45)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity).background(paper)
        } settle: { advance in
            peeking = false
            if advance { go(index + 1, keepPrevious: true) }
        }
        .environment(\.colorScheme, dark ? .dark : .light)
    }

    private func readingMenu(page: PrintedPage) -> some View {
        HStack(alignment: .top, spacing: 11) {
            if let target = railPreview, pages.pages.indices.contains(target) {
                Button {
                    commitRail(target)
                } label: {
                    VStack(spacing: 1) {
                        Text(pages.chapterNames[pages.pages[target].chapter]).font(.headline).lineLimit(1)
                        Text("Page \(target + 1)").font(.subheadline)
                    }
                    .frame(width: 260, height: 62).background(.thickMaterial, in: Capsule())
                    .contentShape(Capsule())
                }
                .buttonStyle(.plain).accessibilityIdentifier("reader.railPreview")
                .accessibilityHint("Jump to this page")
            } else {
                ReaderMenu(progress: Int(Double(page.start) / Double(max(1, pages.total)) * 100),
                           bookmarked: bookmark != nil,
                           entries: reading.bookmarks.count + reading.annotations.count,
                           lock: orientationLocked, guide: guide,
                           credit: book.credit, contents: { present(.contents) },
                           notes: { present(.notes) }, search: { present(.search) }, themes: { present(.settings) },
                           lockPage: toggleLock, lineGuide: toggleGuide, bookmark: toggleBookmark)
            }
            if turn == .scroll {
                ChapterRail(count: pages.pages.count, current: index, preview: $railPreview, jump: commitRail)
            }
        }
    }

    private func commitRail(_ target: Int) {
        railPreview = nil
        showMenu = false
        go(target, keepPrevious: true)
    }

    @ViewBuilder private func pageStack(size: CGSize) -> some View {
        if turn == .scroll {
            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(pages.pages) { current in
                        pageContent(current, size: size)
                            .frame(width: size.width, height: size.height, alignment: .top)
                            .id(current.id)
                    }
                }.scrollTargetLayout()
            }
            .contentMargins(.top, 47, for: .scrollContent)
            .contentMargins(.bottom, 45, for: .scrollContent)
            .scrollIndicators(.hidden)
            .scrollPosition(id: $scrollingID, anchor: .top)
            .onChange(of: scrollingID) { _, id in if let id, index != id { index = id; save() } }
        } else if turn == .fade {
            if let page {
                pageContent(page, size: size)
                    .frame(width: size.width, height: size.height, alignment: .top)
                    .id(index).transition(.opacity)
                    .gesture(DragGesture(minimumDistance: 38).onEnded { value in
                        if abs(value.translation.width) > 38 { go(index + (value.translation.width < 0 ? 1 : -1)) }
                    })
            }
        } else {
            PageTurner(current: index, count: pages.pages.count, curl: turn == .curl,
                       token: PageTurner.Token(dark: dark, label: selected, entries: reading.annotations)) { new in
                guard pages.pages.indices.contains(new) else { return AnyView(EmptyView()) }
                let p = pages.pages[new]
                return AnyView(pageContent(p, size: size)
                    .frame(width: size.width, height: size.height, alignment: .top)
                    .frame(maxWidth: .infinity, maxHeight: .infinity).background(paper))
            } moved: { target in
                go(target)
            }
            .frame(width: size.width + settings.sideInset * 2, height: size.height)
            .id(turn)
        }
    }

    private func pageContent(_ current: PrintedPage, size: CGSize) -> some View {
        VStack(spacing: 0) {
            if let heading = current.heading {
                VStack(spacing: 13) {
                    Text(heading).font(.system(size: min(38, max(24, settings.points * 1.64)), weight: .bold, design: .serif))
                        .multilineTextAlignment(.center).minimumScaleFactor(0.6).lineLimit(2)
                    HStack(spacing: 2) {
                        Rectangle().frame(width: 28, height: 0.6)
                        ForEach(0..<4, id: \.self) { _ in
                            Capsule().frame(width: 2, height: 10).rotationEffect(.degrees(-40))
                        }
                        Rectangle().frame(width: 28, height: 0.6)
                    }
                }.frame(height: 91)
            }
            PageSurface(page: current, settings: settings, annotations: reading.annotations, dark: dark, selection: selected) { fraction in
                if fraction > 0.80 { go(current.id + 1) }
                else if fraction < 0.20 { go(current.id + (settings.bothMargins ? 1 : -1)) }
                else {
                    selected = nil
                    withAnimation(.easeInOut(duration: 0.18)) { showControls.toggle() }
                }
            } annotate: { annotation, edit in
                if edit { mark = annotation } else { shelf.annotate(book, annotation) }
            }
            .frame(width: size.width)
            .accessibilityIdentifier("reader.text")
        }
        .foregroundStyle(foreground)
        .environment(\.colorScheme, dark ? .dark : .light)
        .contentShape(Rectangle())
    }

    private func controls(page: PrintedPage, width: CGFloat) -> some View {
        VStack(spacing: 0) {
            ZStack {
                let left = max(0, pages.chapterEnd(page.id) - page.id)
                let heading = chapterProgress ? "\(left) \(left == 1 ? "page" : "pages") left in chapter" : (sample ? "Sample" : book.title)
                Button(titleMessage ?? heading) { chapterProgress.toggle() }
                    .font(.subheadline).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.72)
                    .padding(.horizontal, 68).accessibilityHint("Switch between title and chapter progress")
                    .accessibilityIdentifier("reader.title")
                    .background {
                        if turn == .scroll { Capsule().fill(.regularMaterial).padding(.horizontal, 54).padding(.vertical, -5) }
                    }
                HStack {
                    if let previous {
                        Button { go(previous, keepPrevious: true) } label: {
                            Label("\(previous + 1)", systemImage: "arrow.uturn.backward.circle.fill")
                                .font(.caption.bold()).padding(.leading, 11)
                                .frame(minWidth: 44, minHeight: 44, alignment: .leading)
                                .contentShape(Rectangle())
                        }.accessibilityLabel("Return to page \(previous + 1)")
                            .accessibilityIdentifier("reader.return")
                    }
                    Spacer()
                    if showControls && !themeHint { closeButton }
                }
            }.padding(.horizontal, 14).frame(height: 46)
            Spacer()
            if jumping {
                pageChooser
            } else if let position = seekPreview, pages.pages.indices.contains(Int(position)) {
                let proposed = Int(position)
                VStack(spacing: 4) {
                    Text(pages.chapterNames[pages.pages[proposed].chapter]).font(.headline).lineLimit(1)
                    Text("Page \(proposed + 1)").font(.caption)
                }.padding().glassEffect(in: .rect(cornerRadius: 20))
            }
            if sample && showControls && !showMenu && !themeHint && !jumping {
                HStack {
                    Cover(book: book, width: 24, shadow: false)
                    VStack(alignment: .leading) {
                        Text(book.title).font(.subheadline.bold()).lineLimit(1)
                        Text(book.author).font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button { shelf.acquire(book) } label: {
                        Text("GET").font(.caption.bold())
                            .foregroundStyle(paper).padding(.horizontal, 14).padding(.vertical, 8)
                            .background(foreground, in: Capsule())
                            .frame(minWidth: 44, minHeight: 44).contentShape(Rectangle())
                    }.accessibilityIdentifier("reader.get")
                }.padding(.horizontal, 16).padding(.vertical, 6).glassEffect()
                    .padding(.horizontal, 17).padding(.bottom, 8)
            }
            ZStack {
                Text(showControls && !themeHint ? "\(index + 1) of \(pages.pages.count)" : "\(index + 1)")
                    .font(.subheadline).foregroundStyle(.secondary).monospacedDigit()
                    .background {
                        if turn == .scroll { Capsule().fill(.regularMaterial).padding(.horizontal, -16).padding(.vertical, -5) }
                    }
                    .frame(maxWidth: .infinity).frame(height: 42)
                    .contentShape(Rectangle())
                    .gesture(DragGesture(minimumDistance: 5)
                        .onChanged { value in
                            let fraction = max(0, min(1, value.location.x / max(1, width)))
                            seekPreview = (fraction * Double(max(0, pages.pages.count - 1))).rounded()
                        }.onEnded { _ in
                            if let value = seekPreview { go(Int(value), keepPrevious: true) }
                            seekPreview = nil
                            jumping = false
                        })
                    .onTapGesture {
                        jumping.toggle()
                        seekPreview = jumping ? Double(index) : nil
                    }
                    .accessibilityHint("Tap to choose a page, or drag to scrub through the book")
                    .accessibilityIdentifier("reader.position")
                    .accessibilityAction(named: "Last Page") { go(pages.pages.count - 1, keepPrevious: true) }
                    .accessibilityAction(named: "First Page") { go(0, keepPrevious: true) }
                    .accessibilityAdjustableAction { direction in
                        switch direction {
                        case .increment: go(index + 1)
                        case .decrement: go(index - 1)
                        @unknown default: break
                        }
                    }
                HStack {
                    if guide {
                        Menu {
                            Picker("Dimming", selection: Binding(
                                get: { Int((settings.guideDimming * 100).rounded()) },
                                set: { shelf.data.preferences.guideDimming = Double($0) / 100 }
                            )) {
                                Text("High").tag(85)
                                Text("Medium").tag(60)
                                Text("Low").tag(35)
                                Text("None").tag(0)
                            }.pickerStyle(.inline)
                            Divider()
                            Button("Turn Off Line Guide") { toggleGuide() }
                        } label: { Image(systemName: "text.aligncenter").frame(width: 42, height: 42) }
                            .accessibilityIdentifier("reader.dimming").accessibilityLabel("Line Guide Dimming")
                    }
                    Spacer()
                    if showControls {
                        Button(action: toggleMenu) {
                            Image(systemName: "line.3.horizontal.decrease")
                                .font(.system(size: 20, weight: .bold)).frame(width: 44, height: 42)
                                .overlay(alignment: .topTrailing) {
                                    if bookmark != nil { Image(systemName: "bookmark.fill").font(.caption).foregroundStyle(.red) }
                                }
                        }.accessibilityLabel("Menu").accessibilityIdentifier("reader.menu")
                            .accessibilityValue(bookmark == nil ? "" : "Bookmarked")
                    } else if turn == .curl && index + 1 < pages.pages.count {
                        Button { peeking = true } label: {
                            Image(systemName: "doc.on.doc").font(.footnote)
                                .opacity(0.26).frame(width: 44, height: 42).contentShape(Rectangle())
                        }.accessibilityLabel("Preview Next Page").accessibilityIdentifier("reader.peek")
                    }
                }.padding(.horizontal, 16)
            }
        }.environment(\.colorScheme, dark ? .dark : .light)
    }

    private var pageChooser: some View {
        let count = pages.pages.count
        let target = max(0, min(count - 1, Int(seekPreview ?? Double(index))))
        return VStack(spacing: 8) {
            HStack {
                Text(pages.chapterNames[pages.pages[target].chapter]).font(.headline).lineLimit(1)
                Spacer()
                Text("Page \(target + 1)").monospacedDigit()
            }
            Slider(value: Binding(get: { Double(target) }, set: { seekPreview = $0 }),
                   in: 0...Double(max(1, count - 1)), step: 1)
                .disabled(count <= 1)
                .accessibilityIdentifier("reader.slider")
            HStack {
                Button("First") { jump(to: 0) }.accessibilityIdentifier("reader.first")
                Spacer()
                Button("Go") { jump(to: target) }.buttonStyle(.borderedProminent)
                    .tint(foreground).foregroundStyle(paper).accessibilityIdentifier("reader.go")
                Spacer()
                Button("Last") { jump(to: count - 1) }.accessibilityIdentifier("reader.last")
            }.font(.subheadline.bold())
        }.padding(20).glassEffect(in: .rect(cornerRadius: 24)).padding(.horizontal, 21)
    }

    private func jump(to target: Int) {
        jumping = false
        seekPreview = nil
        go(target, keepPrevious: true)
    }

    private var closeButton: some View {
        Button { dismiss() } label: { Image(systemName: "xmark").frame(width: 42, height: 42).glassEffect() }
            .accessibilityLabel("Close Book").accessibilityIdentifier("reader.close")
    }

    private func readingGuide(height: Double) -> some View {
        let band = settings.points * 1.75
        let pos = min(height - band, max(0, guidePosition))
        return VStack(spacing: 0) {
            paper.opacity(settings.guideDimming).frame(height: pos).allowsHitTesting(false)
            RoundedRectangle(cornerRadius: 6)
                .stroke(foreground.opacity(0.12), lineWidth: 1)
                .shadow(color: foreground.opacity(0.23), radius: 3, y: 1)
                .frame(height: band).padding(.horizontal, 18).contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance: 1, coordinateSpace: .named("lineGuide"))
                    .onChanged { guideHelp = false; guidePosition = $0.location.y - band / 2 })
                .accessibilityElement().accessibilityLabel("Reading line").accessibilityIdentifier("reader.line")
                .accessibilityAdjustableAction { direction in
                    guideHelp = false
                    guidePosition = min(height - band, max(0, pos + (direction == .increment ? 1 : -1) * settings.points * 1.25))
                }
            paper.opacity(settings.guideDimming).allowsHitTesting(false)
        }.frame(height: height).coordinateSpace(name: "lineGuide")
    }

    @MainActor private func paginate(_ layout: ReadingLayout) async {
        guard let url = book.url else { issue = BookError.missing.localizedDescription; busy = false; return }
        busy = true
        let cached = publication
        let copy = shelf.owns(book) ? shelf.readingCopy(book) : nil
        let worker = Task.detached(priority: .userInitiated) {
            let saved = cached == nil ? copy?.load() : nil
            let source = try cached ?? saved ?? Publication.read(url)
            if let copy, saved == nil, cached == nil || copy.byteCount == 0 {
                // A full disk may prevent caching. The bundled text remains readable.
                try? copy.store(source)
            }
            let result = try Pagination.layout(source, size: layout.size, settings: layout.settings, sample: layout.sample)
            return (source, result)
        }
        do {
            let (source, result) = try await withTaskCancellationHandler { try await worker.value } onCancel: { worker.cancel() }
            guard !Task.isCancelled else { return }
            publication = source
            if let copy, copy.byteCount > 0, reading.copyRemoved == true {
                shelf.data.reads[book.id, default: ReadingState()].copyRemoved = nil
            }
            let fallback = Int(Double(result.total) * reading.fraction)
            let location = shelf.noteLocation ?? selected?.location ?? reading.position ?? page?.start ?? fallback
            shelf.noteLocation = nil
            let next = result.index(containing: location)
            seekPreview = nil
            peeking = false
            jumping = false
            railPreview = nil
            index = next
            scrollingID = next
            pages = result
            generation += 1
            busy = false
            issue = nil
            updateActivity()
            shelf.update(book, position: location, fraction: Double(location) / Double(max(1, result.total)))
        } catch {
            if !Task.isCancelled { busy = false; issue = error.localizedDescription; updateActivity() }
        }
    }

    private func updateActivity() {
        let showingPage = page != nil && !jacket && issue == nil && panel == nil && mark == nil
        shelf.activeReadingID = showingPage ? book.id : nil
    }

    private func go(_ next: Int, keepPrevious: Bool = false) {
        if next >= pages.pages.count { finish = true; return }
        if sample && next == pages.pages.count - 1 { showControls = true }
        guard next >= 0, next != index else { return }
        if keepPrevious { previousLocation = page?.start }
        if turn == .fade { withAnimation(.easeInOut(duration: 0.16)) { index = next } }
        else { index = next }
        scrollingID = next
        selected = nil
        save()
    }
    private func save() {
        guard let page else { return }
        shelf.update(book, position: page.start, fraction: Double(page.start) / Double(max(pages.total, 1)))
    }
    private func toggleMenu() {
        railPreview = nil
        jumping = false
        seekPreview = nil
        if themeHint { shelf.data.dismissedReadingHint = true; themeHint = false }
        withAnimation(.snappy(duration: 0.22)) { showMenu.toggle() }
    }
    private func present(_ selected: Panel) { showMenu = false; panel = selected }
    private func toggleBookmark() {
        guard let page else { return }
        shelf.bookmark(book, at: bookmark ?? page.start)
        toggleMenu()
    }
    private func toggleGuide() {
        showMenu = false
        guide.toggle()
        guideHelp = guide
        flash(guide ? "Line Guide On" : "Line Guide Off")
    }
    private func toggleLock() {
        orientationLocked.toggle()
        showMenu = false
        BooksRotation.set(orientationLocked ? .portrait : .allButUpsideDown) {
            guard orientationLocked else { return }
            orientationLocked = false
            BooksRotation.set(.allButUpsideDown)
            flash("Rotation is unavailable in this window")
        }
        flash(orientationLocked ? "Portrait Orientation Lock On" : "Portrait Orientation Lock Off")
    }
    private func flash(_ message: String, duration: Duration = .seconds(2)) {
        messageID += 1
        let token = messageID
        titleMessage = message
        Task {
            try? await Task.sleep(for: duration)
            if token == messageID { titleMessage = nil }
        }
    }
}

private struct ReaderMenu: View {
    @Environment(\.colorScheme) private var scheme
    let progress: Int
    let bookmarked: Bool
    let entries: Int
    let lock: Bool
    let guide: Bool
    let credit: String
    var contents, notes, search, themes, lockPage, lineGuide, bookmark: () -> Void

    var body: some View {
        VStack(spacing: 5) {
            Button(action: contents) {
                HStack {
                    Text("Contents · \(progress)%")
                    Spacer()
                    Image(systemName: "list.bullet")
                }.padding(.horizontal, 14).frame(height: 47).foregroundStyle(.white)
                    .background(.black.opacity(0.82), in: Capsule())
            }.accessibilityIdentifier("reader.contents")
            if entries > 0 { row("Bookmarks & Highlights · \(entries)", icon: "bookmark", id: "reader.notes", action: notes) }
            row("Search Book", icon: "magnifyingglass", id: "reader.search", action: search)
            row("Themes & Settings", icon: "textformat.size", id: "reader.themes", action: themes)
            HStack(spacing: 5) {
                ShareLink(item: credit) { icon("square.and.arrow.up") }
                Button(action: lockPage) { icon(lock ? "lock.rotation" : "lock.open.rotation", active: lock) }
                    .accessibilityLabel("Orientation Lock").accessibilityIdentifier("reader.rotation")
                    .accessibilityAddTraits(lock ? .isSelected : [])
                Button(action: lineGuide) { icon("text.aligncenter", active: guide) }
                    .accessibilityLabel("Line Guide").accessibilityIdentifier("reader.guide")
                    .accessibilityAddTraits(guide ? .isSelected : [])
                Button(action: bookmark) { icon(bookmarked ? "bookmark.fill" : "bookmark", marked: bookmarked) }
                    .accessibilityLabel(bookmarked ? "Remove Bookmark" : "Add Bookmark").accessibilityIdentifier("reader.bookmark")
            }
        }.buttonStyle(.plain).frame(width: 273).shadow(color: .black.opacity(0.16), radius: 21)
    }

    private func row(_ title: String, icon: String, id: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack { Text(title).lineLimit(1).minimumScaleFactor(0.75); Spacer(); Image(systemName: icon) }
                .padding(.horizontal, 14).frame(height: 47)
                .background(.thickMaterial, in: Capsule()).contentShape(Capsule())
        }.accessibilityIdentifier(id)
    }
    private func icon(_ image: String, active: Bool = false, marked: Bool = false) -> some View {
        let ink = scheme == .dark ? Color.white : Color.black
        return Image(systemName: image).font(.title3)
            .foregroundStyle(marked ? Color.red : active ? (scheme == .dark ? Color.black : Color.white) : ink)
            .frame(maxWidth: .infinity).frame(height: 46)
            .background(active ? ink : Color.clear, in: Capsule())
            .background(.thickMaterial, in: Capsule())
    }
}

private struct PageTurner: UIViewControllerRepresentable {
    struct Token: Equatable {
        let dark: Bool
        let label: NSRange?
        let entries: [Annotation]
    }

    let current: Int
    let count: Int
    let curl: Bool
    let token: Token
    let page: (Int) -> AnyView
    let moved: (Int) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(self) }
    func makeUIViewController(context: Context) -> UIPageViewController {
        let pager = UIPageViewController(transitionStyle: curl ? .pageCurl : .scroll, navigationOrientation: .horizontal)
        pager.dataSource = context.coordinator
        pager.delegate = context.coordinator
        if let start = context.coordinator.controller(current) { pager.setViewControllers([start], direction: .forward, animated: false) }
        for gesture in pager.gestureRecognizers where gesture is UITapGestureRecognizer { gesture.isEnabled = false }
        return pager
    }
    func updateUIViewController(_ pager: UIPageViewController, context: Context) {
        let coordinator = context.coordinator
        let refresh = coordinator.parent.token != token
        coordinator.parent = self
        guard !coordinator.transitioning, let old = pager.viewControllers?.first?.view.tag,
              (old != current || refresh), let next = coordinator.controller(current) else { return }
        let animate = !refresh && abs(old - current) == 1
        coordinator.transitioning = animate
        pager.setViewControllers([next], direction: old < current ? .forward : .reverse, animated: animate) { _ in
            coordinator.transitioning = false
        }
    }

    final class Coordinator: NSObject, UIPageViewControllerDataSource, UIPageViewControllerDelegate {
        var parent: PageTurner
        var transitioning = false
        init(_ parent: PageTurner) { self.parent = parent }
        func controller(_ index: Int) -> UIViewController? {
            guard (0..<parent.count).contains(index) else { return nil }
            let controller = UIHostingController(rootView: parent.page(index))
            controller.safeAreaRegions = []
            controller.view.tag = index
            return controller
        }
        func pageViewController(_ pageViewController: UIPageViewController, viewControllerBefore viewController: UIViewController) -> UIViewController? {
            controller(viewController.view.tag - 1)
        }
        func pageViewController(_ pageViewController: UIPageViewController, viewControllerAfter viewController: UIViewController) -> UIViewController? {
            controller(viewController.view.tag + 1)
        }
        func pageViewController(_ pageViewController: UIPageViewController, willTransitionTo pendingViewControllers: [UIViewController]) {
            transitioning = true
        }
        func pageViewController(_ pageViewController: UIPageViewController, didFinishAnimating finished: Bool,
                                previousViewControllers: [UIViewController], transitionCompleted completed: Bool) {
            transitioning = false
            if completed, let index = pageViewController.viewControllers?.first?.view.tag { parent.moved(index) }
        }
    }
}
