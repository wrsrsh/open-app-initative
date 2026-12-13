import SwiftUI
import Vision

struct SearchScreen: View {
    @Environment(Library.self) private var library
    @Binding var query: String
    let close: () -> Void
    @FocusState private var typing: Bool
    @State private var actions = PhotoActions()
    @State private var collections = false
    @State private var help = false
    @StateObject private var speech=LocalSpeech()
    @Environment(\.scenePhase) private var phase
    @State private var sample:Task<Void,Never>?
    @State private var startVoice: Task<Void,Never>?
    private var usingVoice:Bool {speech.listening || speech.connecting || sample != nil}
    @Namespace private var namespace
    private var term: String { query.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var rows: [Photo] { library.visible.filter { $0.matches(term, albums: library.albums) } }
    private var matchingAlbums: [Album] { library.albums.filter { $0.name.localizedStandardContains(term) } }
    private var matchingFolders: [Folder] { Folder.allCases.filter { !$0.protected && $0.rawValue.localizedStandardContains(term) } }

    var body: some View {
        let results = rows
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    HStack {
                        Text("Search").font(.largeTitle.bold())
                        Spacer()
                        if !term.isEmpty && !collections {
                            SelectButtons(actions: actions, rows: results)
                        }
                    }.frame(minHeight: 44)
                    Button { help = true } label: {
                        HStack(spacing: 5) {
                            Text("Search This Device").font(.subheadline.weight(.medium)).foregroundStyle(.secondary)
                            Image(systemName: "info.circle").font(.footnote).foregroundStyle(Color.accentColor)
                        }
                    }.buttonStyle(.plain)
                }.padding(.horizontal, 16)
                if term.isEmpty {
                    recents
                } else {
                    Picker("Search Category", selection: $collections) {
                        Text("Photos (\(results.count))").tag(false)
                        Text("Collections (\(matchingAlbums.count + matchingFolders.count))").tag(true)
                    }
                    .pickerStyle(.segmented).padding(6).glassEffect(.regular, in: .capsule).padding(.horizontal, 16)
                    if collections {
                        if matchingAlbums.isEmpty && matchingFolders.isEmpty { none }
                        else {
                            VStack(spacing: 12) {
                                ForEach(matchingAlbums) { album in
                                    NavigationLink(value: CollectionRoute.album(album.id)) {
                                        result(album.name, photos: library.items(album))
                                    }
                                }
                                ForEach(matchingFolders) { folder in
                                    NavigationLink(value: CollectionRoute.folder(folder)) {
                                        result(folder.rawValue, photos: library.items(folder))
                                    }
                                }
                            }.buttonStyle(.plain).padding(.horizontal, 16)
                        }
                    } else if results.isEmpty { none }
                    else {
                        Text("\(results.count) Result\(results.count == 1 ? "" : "s")")
                            .font(.headline).padding(.horizontal, 16)
                        GridContent(rows: results, actions: actions, namespace: namespace)
                    }
                }
            }.frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollDismissesKeyboard(.interactively)
        .toolbarVisibility(.hidden, for: .navigationBar)
        .toolbarVisibility(.hidden, for: .tabBar)
        .safeAreaInset(edge: .bottom) {
            if actions.selectionMode { SelectionControls(actions: actions, rows: results) }
            else { searchControls }
        }
        .task {
            if query.isEmpty {
                try? await Task.sleep(for: .milliseconds(220))
                if !Task.isCancelled { typing = true }
            }
        }
        .navigationDestination(for: CollectionRoute.self) { CollectionDestination(route: $0) }
        .photoActions(actions, in: namespace)
        .onChange(of: query) { _, _ in actions.clear() }
        .onChange(of: collections) { _, _ in actions.clear() }
        .onChange(of: actions.request?.id) { _, id in if id != nil { library.remember(query) } }
        .onChange(of:speech.draft) {_,text in if !text.isEmpty {query=text} }
        .onChange(of:typing) {_,focused in if focused && usingVoice {endVoice()} }
        .onChange(of:phase) {_,next in if next == .background || (next == .inactive && speech.listening) {endVoice()} }
        .onDisappear {endVoice()}
        .alert("Voice Search",isPresented:Binding(get:{speech.message != nil},set:{if !$0 {speech.message=nil}})) {
            Button("OK"){speech.message=nil;typing=true}
        } message:{Text(speech.message ?? "")}
        .alert("Search This Device", isPresented: $help) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Search dates, albums, favorites, captions, descriptions, place names, keywords, and recognized text in imported photos. Hidden and deleted items are excluded.")
        }
    }

    private var searchControls: some View {
        VStack(alignment:.leading,spacing:4) {
        if usingVoice {
            HStack(spacing:6) {
                Image(systemName:"waveform")
                Text(sample != nil ? "Example voice input" : speech.connecting ? "Starting…" : "Listening on this device")
            }.font(.footnote.weight(.medium)).foregroundStyle(.white)
                .padding(.horizontal,10).padding(.vertical,6)
                .background(Color.blue,in:.capsule).padding(.leading,16)
                .accessibilityElement(children:.combine).accessibilityIdentifier("search.listening")
        }
        HStack(spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                TextField("Search your library…", text: $query)
                    .focused($typing)
                    .submitLabel(.search)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
                    .onSubmit { library.remember(query) }
                    .accessibilityIdentifier("library.search")
                if !query.isEmpty && !usingVoice {
                    Button { query = ""; typing = true } label: {
                        Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
                    }.accessibilityLabel("Clear search")
                }
                Button {
                    if usingVoice {endVoice()} else {beginVoice()}
                } label:{
                    Image(systemName:usingVoice ? "stop.circle.fill":"mic.fill")
                        .font(.title3).foregroundStyle(usingVoice ? Color.red:Color.secondary)
                        .frame(width:33,height:44).contentShape(.rect)
                }.accessibilityLabel(usingVoice ? "Stop listening":"Voice search")
                    .accessibilityIdentifier("search.voice")
            }
            .padding(.horizontal, 14).frame(minHeight: 48)
            .glassEffect(.regular, in: .capsule)
            Button { typing = false; close() } label: {
                Image(systemName: "xmark").font(.title3).frame(width: 48, height: 48)
            }
            .buttonStyle(.plain)
            .glassEffect(.regular.interactive(), in: .circle)
            .accessibilityLabel("Close search")
        }
        .padding(.horizontal, 8).padding(.vertical, 6)
        }
    }

    private func beginVoice() {
        typing=false
        speech.draft=""
        collections=false
        #if DEBUG
        let args=ProcessInfo.processInfo.arguments
        if args.contains("-fixture-library") {
            if args.contains("-voice-example") {
                sample=Task { @MainActor in
                    do {try await Task.sleep(for:.milliseconds(2300))}
                    catch {return}
                    speech.draft="Portrait"
                    sample=nil
                }
            } else {speech.message="Speech input is off in the example library."}
            return
        }
        #endif
        startVoice=Task { @MainActor in
            guard !Task.isCancelled else {return}
            await speech.start()
        }
    }
    private func endVoice() {
        startVoice?.cancel()
        sample?.cancel()
        sample=nil
        speech.stop()
    }

    private var none: some View {
        VStack(spacing: 6) {
            Text("No Results").font(.title2.bold())
            Text("Try another date, caption, or keyword.").font(.subheadline).foregroundStyle(.secondary)
        }.padding(.vertical, 135).frame(maxWidth: .infinity)
    }

    private var recents: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Recents").font(.title2.bold())
                Spacer()
                if !library.state.recentQueries.isEmpty {
                    Button("Clear") { library.change { $0.recentQueries = [] } }.smallPill()
                }
            }
            let viewed = library.items(.viewed)
            if let last = viewed.last {
                NavigationLink(value: CollectionRoute.folder(.viewed)) {
                    Card(title: "Recently Viewed", photo: last, icon: nil)
                        .frame(width: 118, height: 118)
                }.buttonStyle(.plain)
            }
            ForEach(library.state.recentQueries, id: \.self) { past in
                Button { query = past } label: {
                    Label(past, systemImage: "clock.arrow.circlepath").lineLimit(1)
                }.buttonStyle(.plain).padding(.vertical, 7)
            }
            if viewed.isEmpty && library.state.recentQueries.isEmpty {
                Text("Try a date, caption, or keyword.").font(.subheadline).foregroundStyle(.secondary)
                ScrollView(.horizontal) {
                    HStack {
                        ForEach(["October", "Favorites", "Videos", "Ocean"], id: \.self) { term in
                            Button(term) { query = term }.buttonStyle(.glass)
                        }
                    }
                }.scrollIndicators(.hidden)
            }
        }.padding(.horizontal, 16)
    }

    private func result(_ name: String, photos: [Photo]) -> some View {
        HStack {
            Card(title: "", photo: photos.last, icon: nil).frame(width: 65, height: 65)
            VStack(alignment: .leading) { Text(name).font(.headline); Text(photos.summary).font(.footnote).foregroundStyle(.secondary) }
            Spacer()
            Image(systemName: "chevron.right").foregroundStyle(.secondary)
        }.contentShape(Rectangle())
    }
}

enum TextIndex {
    static func scan(_ url: URL) async -> String {
        guard let image = await PhotoRenderer.load(url, movie: false, edit: Adjustment(), size: 1600)?.cgImage else { return "" }
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .fast
        request.usesLanguageCorrection = false
        do {
            try VNImageRequestHandler(cgImage: image).perform([request])
            let text = (request.results ?? []).compactMap { $0.topCandidates(1).first?.string }.joined(separator: " ")
            return String(text.prefix(10_000))
        } catch { return "" }
    }
}
