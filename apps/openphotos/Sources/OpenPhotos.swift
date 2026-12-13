import SwiftUI
import PhotosUI
import LocalAuthentication

@main
struct OpenPhotosApp: App {
    @State private var library = Library()
    @Environment(\.scenePhase) private var phase
    var body: some Scene {
        WindowGroup {
            PhotosRoot()
                .environment(library)
                .overlay { if phase == .background { Color(uiColor: .systemBackground).ignoresSafeArea() } }
                .onChange(of: phase) { _, next in
                    if next == .active { library.removeExpired() }
                    if next == .background && library.copying {library.pauseRequested=true}
                }
        }
    }
}

enum PhotosTab: Hashable { case library, collections, search }

struct PhotosRoot: View {
    @Environment(Library.self) private var library
    @State private var tab: PhotosTab = .library
    @State private var previous: PhotosTab = .library
    @State private var resetScroll = 0
    @State private var welcome = false
    @State private var query = ""
    var body: some View {
        @Bindable var library = library
        TabView(selection: Binding(get: { tab }, set: { next in
            if tab == next && next == .library { resetScroll += 1 }
            if tab != .search { previous = tab }
            tab = next
        })) {
            Tab("Library", systemImage: "photo.fill.on.rectangle.fill", value: .library) {
                LibraryScreen(tab: $tab, resetScroll: resetScroll)
            }
            Tab("Collections", systemImage: "rectangle.stack.fill", value: .collections) {
                CollectionsScreen()
            }
            Tab(value: PhotosTab.search, role: .search) {
                NavigationStack {
                    SearchScreen(query: $query) {
                        library.remember(query)
                        query = ""
                        tab = previous
                    }
                }
            }
        }
        .onAppear { welcome = !library.state.hasSeenWelcome && library.message == nil }
        .sheet(isPresented: $welcome) {
            WelcomeScreen {
                library.change { $0.hasSeenWelcome = true }
                welcome = false
            }
            .interactiveDismissDisabled()
        }
        .overlay {
            if library.loading {
                ProgressView("Importing…")
                    .padding(26).glassEffect(.regular, in: .rect(cornerRadius: 24))
            }
        }
        .alert("OpenPhotos", isPresented: Binding(get: { library.message != nil }, set: {
            if !$0 { library.message = nil }
        })) {
            Button("OK", role: .cancel) { library.message = nil }
        } message: { Text(library.message ?? "") }
    }
}

private struct WelcomeScreen: View {
    let finish: () -> Void
    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 26) {
                    Text("Welcome to OpenPhotos")
                        .font(.title2.bold())
                    row("rectangle.stack.person.crop", "A library on this device",
                        "Browse the example library, or choose your own photos and videos from the profile in Collections.")
                    row("rectangle.stack", "Organize your favorites",
                        "Create albums, pin collections, and find items by date, caption, keyword, or rating.")
                    row("slider.horizontal.3", "Edit a copy",
                        "Your changes stay in OpenPhotos. The originals in your system library are never changed or deleted.")
                }
                .padding(.horizontal, 38).padding(.top, 72)
            }
            Button("Continue", action: finish)
                .buttonStyle(.glassProminent).buttonSizing(.flexible).controlSize(.extraLarge)
                .fontWeight(.semibold).padding(.horizontal, 38).padding(.vertical, 16)
                .accessibilityIdentifier("welcome.continue")
        }
    }
    private func row(_ symbol: String, _ title: String, _ explanation: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: symbol).font(.system(size: 32)).foregroundStyle(Color.accentColor).frame(width: 46)
            VStack(alignment: .leading, spacing: 0) {
                Text(title).fontWeight(.semibold)
                Text(explanation).foregroundStyle(.secondary)
            }
        }
    }
}

struct CircleControl: View {
    let label: String
    let symbol: String
    var size: CGFloat = 44
    var emphasized = false
    var action: () -> Void

    init(_ label: String, _ symbol: String, size: CGFloat = 44, emphasized: Bool = false,
         action: @escaping () -> Void) {
        self.label = label
        self.symbol = symbol
        self.size = size
        self.emphasized = emphasized
        self.action = action
    }
    var body: some View {
        Button(action: action) {
            Image(systemName: symbol).font(.system(size: 20, weight: .medium))
                .frame(width: size, height: size)
                .contentShape(Circle())
                .foregroundStyle(emphasized ? Color.white : .primary)
                .glassEffect(emphasized ? .regular.tint(.accentColor).interactive() : .regular.interactive(), in: .circle)
        }
        .buttonStyle(.plain).accessibilityLabel(label)
    }
}

struct PhotoImportButton: View {
    @Environment(Library.self) private var library
    @State private var choices: [PhotosPickerItem] = []
    var body: some View {
        PhotosPicker(selection: $choices, selectionBehavior: .ordered, matching: .any(of: [.images, .videos]),
                     preferredItemEncoding: .current) {
            Label("Import Photos & Videos", systemImage: "square.and.arrow.down")
        }
        .accessibilityIdentifier("import.photos")
        .disabled(library.loading)
        .onChange(of: choices) { _, selected in
            guard !selected.isEmpty else { return }
            choices = []
            Task { await library.importItems(selected) }
        }
    }
}

struct ProfileScreen: View {
    @Environment(Library.self) private var library
    @Environment(\.dismiss) private var dismiss
    @State private var showRemove = false
    @State private var resetFeatured = false
    @State private var note: String?
    var body: some View {
        NavigationStack {
            List {
                Section {
                    VStack(spacing: 8) {
                        Image(systemName: "person.crop.circle.fill").font(.system(size: 60)).foregroundStyle(.secondary)
                        Text("OpenPhotos").font(.title2.bold())
                        let photos = library.visible.filter { !$0.isVideo }.count
                        let videos = library.visible.count - photos
                        Text("\(photos) Photos, \(videos) Video\(videos == 1 ? "" : "s")")
                            .font(.subheadline).foregroundStyle(.secondary)
                        Text("On This iPhone").font(.footnote.weight(.medium)).foregroundStyle(.secondary)
                        FolderCopyControls()
                    }.frame(maxWidth: .infinity).listRowBackground(Color.clear)
                }
                Section {
                    PhotoImportButton()
                    NavigationLink("Example photos & credits") { CreditsScreen() }
                    Button("Add Nine Example Photos") {library.addExamples(limit:9)}
                        .accessibilityIdentifier("profile.examples")
                    if library.visible.contains(where: { $0.sample != nil }) {
                        Button("Remove Example Media", role: .destructive) { showRemove = true }
                    }
                } footer: { Text("OpenPhotos keeps its own copies on this device. Changes here do not update your system Photos library or sync to other devices.") }
                Section {
                    Toggle("Show Hidden Album", isOn: Binding(get: { library.state.showHidden }, set: { next in
                        library.change { $0.showHidden = next }
                    }))
                    Toggle("Lock Private Collections", isOn: Binding(get: { library.state.lockCollections }, set: { next in
                        if next { library.change { $0.lockCollections = true } }
                        else {
                            Task {
                                do {
                                    try await PrivateAccess.unlock()
                                    library.change { $0.lockCollections = false }
                                } catch { note = error.localizedDescription }
                            }
                        }
                    }))
                } footer: { Text("Hidden and Recently Deleted use your device passcode, Face ID, or Touch ID when one is configured. Without a passcode they open after a confirmation.") }
                Section("Search & activity") {
                    Button("Clear Recent Searches") { library.change { $0.recentQueries = [] } }
                    Button("Clear Recently Viewed") { library.update(Set(library.state.photos.map(\.id))) { $0.viewed = nil } }
                }
                Section {
                    Button("Reset Suggested Photos") { resetFeatured = true }
                        .accessibilityIdentifier("profile.resetFeatured")
                } footer: {
                    Text("Featured Photos prioritizes favorites, ratings and recent photos. Feature Less removes a picture from these suggestions on this device.")
                }
            }
            .navigationTitle("Account").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button(role: .close) { dismiss() }.accessibilityIdentifier("profile.close") } }
            .alert("Reset Suggested Photos?", isPresented: $resetFeatured) {
                Button("Reset", role: .destructive) {
                    let ids = Set(library.state.photos.filter { $0.excludedFromFeatured == true }.map(\.id))
                    if !ids.isEmpty { library.update(ids) { $0.excludedFromFeatured = nil } }
                }
                Button("Cancel", role: .cancel) {}
            } message: { Text("Photos you chose to feature less can appear again. Hidden and deleted items remain private.") }
            .alert("Remove Example Media?", isPresented: $showRemove) {
                Button("Move to Recently Deleted", role: .destructive) {
                    library.moveToTrash(Set(library.visible.filter { $0.sample != nil }.map(\.id)))
                }
                Button("Cancel", role: .cancel) {}
            } message: { Text("This includes edited examples and duplicates. You can recover them for 30 days.") }
            .alert("Couldn’t Unlock", isPresented: Binding(get: { note != nil }, set: { if !$0 { note = nil } })) {
                Button("OK", role: .cancel) {}
            } message: { Text(note ?? "") }
        }
    }
}

enum PrivateAccess {
    static func unlock() async throws {
        let context = LAContext()
        var failure: NSError?
        if context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &failure) {
            let allowed = try await context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: "View private collections in OpenPhotos")
            if !allowed { throw LAError(.authenticationFailed) }
        } else if failure?.code != LAError.passcodeNotSet.rawValue {
            throw failure ?? LAError(.authenticationFailed) as NSError
        }
    }
}

private struct CreditsScreen: View {
    var body: some View {
        List {
            Section {
                Text("Example photographs are from Unsplash. Earth footage is an excerpt from NASA. Titles, dates, keywords, and trip groupings are illustrative.")
                Link("Unsplash License", destination: URL(string: "https://unsplash.com/license")!)
            }
            if let url = Bundle.main.photoResource("sample-library.json"),
               let data = try? Data(contentsOf: url), let samples = try? JSONDecoder().decode([Sample].self, from: data) {
                ForEach(samples, id: \.file) { sample in
                    if let source = URL(string: sample.source) {
                        Link(destination: source) {
                            VStack(alignment: .leading) {
                                Text(sample.label).fontWeight(.medium)
                                Text(sample.author).font(.caption).foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }
        }
        .navigationTitle("Example Media")
    }
}
