import SwiftUI

struct MemoryShare: View {
    private enum Mode: String, CaseIterable, Identifiable {
        case movie, edited, originals
        var id: Self { self }

        var title: String {
            switch self {
            case .movie: "Slideshow Video"
            case .edited: "Edited Items"
            case .originals: "Unmodified Originals"
            }
        }

        var symbol: String {
            switch self {
            case .movie: "film.stack"
            case .edited: "photo.on.rectangle.angled"
            case .originals: "doc.on.doc"
            }
        }
    }

    @Environment(Library.self) private var library
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var phase
    let photos: [Photo]
    let settings: MemorySettings
    let title: String
    @State private var mode = Mode.movie
    @State private var job: Task<Void, Never>?
    @State private var stage = ""
    @State private var progress: Double?
    @State private var error: String?
    @State private var prepared: SharedItems?
    @State private var sharing: SharedItems?
    @State private var movie = MoviePlayer()
    @State private var film: MemoryFilm?
    @State private var saved = false
    @State private var saving = false

    var body: some View {
        NavigationStack {
            Group {
                if job != nil {
                    preparing
                } else if let film {
                    movieReview(film)
                } else if let prepared {
                    fileReview(prepared)
                } else {
                    choices
                }
            }
            .navigationTitle(prepared == nil ? "Share Slideshow" : mode.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(role: .cancel) { discard(); dismiss() }
                        .accessibilityIdentifier("memory-share.close").disabled(saving)
                }
                if let prepared {
                    ToolbarItem(placement: .primaryAction) {
                        Button("Share", systemImage: "square.and.arrow.up") {
                            movie.pause()
                            sharing = prepared
                        }.accessibilityIdentifier("memory-share.send").disabled(saving)
                    }
                }
            }
            .sheet(item: $sharing, onDismiss: discard) { payload in
                SystemShare(payload: payload) { success in
                    if success { library.update(payload.photoIDs) { $0.shared = .now } }
                }
            }
            .alert("Unable to Prepare Slideshow", isPresented: Binding(
                get: { error != nil }, set: { if !$0 { error = nil } }
            )) {
                Button("OK", role: .cancel) {}
            } message: { Text(error ?? "") }
        }
        .presentationDragIndicator(.visible)
        .interactiveDismissDisabled(saving)
        .onDisappear { if sharing == nil { discard() } }
        .onChange(of: phase) { _, state in if state != .active { movie.pause() } }
    }

    private var choices: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(spacing: 15) {
                    previews
                    VStack(spacing: 3) {
                        Text(title).font(.title3.bold()).multilineTextAlignment(.center)
                        Text(photos.summary).font(.subheadline).foregroundStyle(.secondary)
                    }
                    VStack(spacing: 0) {
                        ForEach(Mode.allCases) { option in
                            if option != .movie { Divider().padding(.leading, 60) }
                            Button { mode = option } label: {
                                HStack(spacing: 12) {
                                    Image(systemName: option.symbol)
                                        .font(.title3).foregroundStyle(.tint).frame(width: 30)
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text(option.title).font(.headline)
                                        Text(detail(option)).font(.footnote).foregroundStyle(.secondary)
                                            .fixedSize(horizontal: false, vertical: true)
                                    }
                                    Spacer(minLength: 0)
                                    if mode == option {
                                        Image(systemName: "checkmark.circle.fill")
                                            .font(.title3).foregroundStyle(.tint)
                                    }
                                }
                                .padding(15).contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityIdentifier("memory-share.\(option.rawValue)")
                            .accessibilityAddTraits(mode == option ? .isSelected : [])
                        }
                    }
                    .background(.quaternary, in: .rect(cornerRadius: 23))
                    .padding(.horizontal)
                }.padding(.top, 12)
            }
            Button {
                prepare()
            } label: {
                Text(mode == .movie ? "Create Video" : "Prepare \(photos.summary)")
                    .font(.headline).frame(maxWidth: .infinity).padding(.vertical, 6)
            }
            .buttonStyle(.borderedProminent)
            .padding()
            .accessibilityIdentifier("memory-share.prepare")
        }
    }

    private var previews: some View {
        HStack(spacing: 4) {
            ForEach(photos.prefix(5)) { item in
                Thumbnail(item: version(item), size: 340)
                    .frame(maxWidth: 96).clipShape(.rect(cornerRadius: 12))
                    .overlay(alignment: .bottomTrailing) {
                        if item.isVideo { Image(systemName: "video.fill").shadow(radius: 2).padding(7) }
                    }
            }
        }.frame(height: 108).padding(.horizontal, 12).accessibilityHidden(true)
    }

    private func detail(_ option: Mode) -> String {
        switch option {
        case .movie:
            let duration = photos.reduce(0.0) { $0 + ($1.isVideo ? $1.displayDuration : settings.duration) }
            let music = settings.muted ? "Muted" : settings.music == .none ? "Video sound" : settings.music.label
            return "One MP4, \(duration.rounded().playbackLabel) · \(music). Plays the slides once with the current look and timing."
        case .edited: return "Separate files with the selected look, photo edits and video trims. No slideshow music."
        case .originals: return "The full original files, including any location metadata and content removed by cropping or trimming."
        }
    }

    private var preparing: some View {
        VStack(spacing: 20) {
            if let progress {
                ProgressView(value: progress).padding(.horizontal, 48)
            } else {
                ProgressView().controlSize(.large)
            }
            Text(stage).font(.headline).accessibilityIdentifier("memory-share.status")
            Button("Cancel") { discard() }
                .accessibilityIdentifier("memory-share.stop")
        }
    }

    private func movieReview(_ film: MemoryFilm) -> some View {
        VStack(spacing: 12) {
            PlayerSurface(player: movie.player)
                .background(.black).clipShape(.rect(cornerRadius: 18))
                .aspectRatio(9.0 / 16.0, contentMode: .fit)
                .accessibilityLabel("Slideshow video preview")
            MovieControls(movie: movie, controlID: "memory-review")
            let pixels = "\(Int(film.dimensions.width)) × \(Int(film.dimensions.height))"
            Text("\(pixels) · \(film.duration.rounded().playbackLabel) · \(film.hasAudio ? "With Audio" : "Silent")")
                .font(.subheadline).foregroundStyle(.secondary).monospacedDigit()
                .accessibilityIdentifier("memory-share.report")
            Button {
                save(film)
            } label: {
                Label(saved ? "Saved to Library" : "Save Video to Library",
                      systemImage: saved ? "checkmark.circle.fill" : "square.and.arrow.down")
            }
            .buttonStyle(.borderedProminent).disabled(saving || saved)
            .accessibilityIdentifier("memory-share.save")
            back
        }.padding(.vertical, 12)
    }

    private func fileReview(_ payload: SharedItems) -> some View {
        VStack {
            List {
                Section {
                    ForEach(Array(photos.enumerated()), id: \.element.id) { index, item in
                        HStack(spacing: 14) {
                            Thumbnail(item: version(item), size: 148)
                                .frame(width: 56, height: 56)
                                .clipShape(.rect(cornerRadius: 9))
                            VStack(alignment: .leading) {
                                Text(item.title).lineLimit(2)
                                Text(payload.urls[index].lastPathComponent)
                                    .font(.footnote).foregroundStyle(.secondary)
                                    .lineLimit(1).truncationMode(.middle)
                                    .accessibilityIdentifier("memory-share.file.\(item.id)")
                            }
                        }
                        .accessibilityElement(children: .contain)
                    }
                } header: {
                    Text("\(payload.urls.count) Files").accessibilityIdentifier("memory-share.count")
                } footer: { Text(detail(mode)) }
            }
            back
        }
    }

    private var back: some View {
        Button("Change Format") { discard() }
            .disabled(saving).accessibilityIdentifier("memory-share.change")
    }

    @State private var ticket = UUID()

    private func version(_ item: Photo) -> Photo {
        var result = item
        if mode == .originals {
            result.edit = Adjustment()
            result.trimmedFile = nil
            result.trimmedDuration = nil
            result.trimmedStart = nil
            result.trimmedEnd = nil
        } else if !result.isVideo, settings.look != .original {
            result.edit.look = settings.look
        }
        return result
    }

    private func prepare() {
        guard job == nil else { return }
        let request = UUID()
        ticket = request
        stage = "Preparing…"
        progress = nil
        let selection = mode
        let inputs = photos.map { item in
            MemoryFilmItem(item: version(item), file: library.mediaURL(item, original: selection == .originals))
        }
        job = Task {
            defer { if ticket == request { job = nil } }
            var urls: [URL] = []
            do {
                if selection == .movie {
                    let song = try settings.music.source(in: library.root)
                    let result = try await MemoryMovieExporter().export(inputs, settings: settings, song: song) {
                        message, fraction in
                        if ticket == request {
                            stage = message
                            progress = fraction
                        }
                    }
                    guard !Task.isCancelled, ticket == request else { result.cleanUp(); return }
                    film = result
                    movie.muted = !result.hasAudio
                    movie.open(result.url, duration: result.duration, autoplay: false)
                    urls = [result.url]
                } else {
                    for (index, input) in inputs.enumerated() {
                        try Task.checkCancellation()
                        stage = "Preparing File \(index + 1) of \(inputs.count)"
                        guard FileManager.default.isReadableFile(atPath: input.file.path) else {
                            throw MediaError.unavailable
                        }
                        if selection == .originals {
                            urls.append(input.file)
                        } else {
                            urls.append(try await PhotoRenderer.shareURL(input.file, item: input.item))
                        }
                    }
                    try Task.checkCancellation()
                }
                prepared = SharedItems(urls: urls, photoIDs: Set(photos.map(\.id)))
            } catch {
                SharedItems(urls: urls, photoIDs: []).cleanUp()
                if !Task.isCancelled && ticket == request { self.error = error.localizedDescription }
            }
        }
    }

    private func save(_ film: MemoryFilm) {
        guard !saving, !saved else { return }
        saving = true
        movie.pause()
        Task {
            defer { saving = false }
            do {
                try await library.saveMovie(film, title: title, from: photos)
                saved = true
            } catch { self.error = error.localizedDescription }
        }
    }

    private func discard() {
        ticket = UUID()
        job?.cancel()
        job = nil
        movie.stop()
        prepared?.cleanUp()
        prepared = nil
        film = nil
        saved = false
        progress = nil
    }
}
