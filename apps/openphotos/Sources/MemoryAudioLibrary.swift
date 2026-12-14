import Foundation
import AVFAudio

private enum ImportedAudio {
    static func copy(_ file: URL, to folder: URL, scoped: Bool) throws -> MemoryTrack {
        guard !scoped || file.startAccessingSecurityScopedResource() else { throw MediaError.unavailable }
        defer { if scoped { file.stopAccessingSecurityScopedResource() } }
        guard let format = MemoryTrack.Format(rawValue: file.pathExtension.lowercased()) else {
            throw MemoryTrack.Invalid.format
        }

        let fm = FileManager.default
        let temporary = folder.appendingPathComponent(UUID().uuidString).appendingPathExtension(format.rawValue)
        defer { try? fm.removeItem(at: temporary) }
        var coordinationFailure: NSError?
        var copied: Result<Void, Error> = .failure(MediaError.unavailable)
        NSFileCoordinator().coordinate(readingItemAt: file, options: [], error: &coordinationFailure) { source in
            copied = Result {
                let info = try source.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey])
                guard info.isRegularFile == true, info.isSymbolicLink != true else { throw MediaError.unreadable }
                try fm.copyItem(at: source, to: temporary)
                try fm.setAttributes([.protectionKey: FileProtectionType.complete], ofItemAtPath: temporary.path)
            }
        }
        if let coordinationFailure { throw coordinationFailure }
        try copied.get()
        let player: AVAudioPlayer
        do { player = try AVAudioPlayer(contentsOf: temporary) }
        catch { throw MemoryTrack.Invalid.format }
        let track = try MemoryTrack(source: file, duration: player.duration)
        try fm.moveItem(at: temporary, to: track.url(in: folder))
        return track
    }
}

extension Library {
    var musicLibrary: [MemoryTrack] { state.soundtracks ?? [] }

    func importMusic(_ file: URL, scoped: Bool) async throws -> Music {
        let folder = root
        let track = try await Task.detached(priority: .userInitiated) {
            try ImportedAudio.copy(file, to: folder, scoped: scoped)
        }.value
        do {
            try Task.checkCancellation()
            guard change({ state in
                var values = state.soundtracks ?? []
                values.insert(track, at: 0)
                state.soundtracks = values
            }) else { throw MediaError.cannotSave }
            return .imported(track)
        } catch {
            try? FileManager.default.removeItem(at: track.url(in: folder))
            throw error
        }
    }

    func memoriesUsing(_ track: MemoryTrack) -> Int {
        state.albums.filter { $0.playback?.music.id == track.id.uuidString }.count
    }

    func removeMusic(_ track: MemoryTrack) throws {
        guard memoriesUsing(track) == 0, musicLibrary.contains(track) else { throw MediaError.unavailable }
        guard change({ $0.soundtracks?.removeAll { $0 == track } }) else { throw MediaError.cannotSave }
        let url = track.url(in: root)
        guard FileManager.default.fileExists(atPath: url.path) else { return }
        do { try FileManager.default.removeItem(at: url) }
        catch {
            change { $0.soundtracks?.append(track) }
            throw error
        }
    }

    #if DEBUG && targetEnvironment(simulator)
    var musicExample: URL? {
        guard root.lastPathComponent == "FixtureLibrary",
              ProcessInfo.processInfo.arguments.contains("-memory-film-example") else { return nil }
        let file = root.appendingPathComponent("Morning Walk.m4a")
        return FileManager.default.fileExists(atPath: file.path) ? file : nil
    }
    #endif
}
