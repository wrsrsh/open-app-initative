import Foundation

enum AudioChecks {
    static func run() throws {
        let wav = FieldExample.wave()
        func read16(_ i: Int) -> Int { Int(wav[i]) + (Int(wav[i + 1]) << 8) }
        func read32(_ i: Int) -> Int { read16(i) + (read16(i + 2) << 16) }
        precondition(wav.count == 44 + 96_000 * 2)
        precondition(Data(wav[0..<4]) == Data("RIFF".utf8) && read32(4) == wav.count - 8)
        precondition(Data(wav[8..<16]) == Data("WAVEfmt ".utf8) && read32(16) == 16)
        precondition(read16(20) == 1 && read16(22) == 1)
        precondition(read32(24) == 16_000 && read32(28) == 32_000)
        precondition(read16(32) == 2 && read16(34) == 16)
        precondition(Data(wav[36..<40]) == Data("data".utf8) && read32(40) == 192_000)
        var peaks = Array(repeating: 0, count: 9)
        var tones = Array(repeating: 0, count: 9)
        var previous = 0
        for frame in 0..<96_000 {
            let value = Int(Int16(truncatingIfNeeded: read16(44 + frame * 2)))
            let local = frame % 32_000
            let call = frame / 32_000
            let relative = local - 4_480
            if relative < 0 || relative >= 17_760 || relative % 5_920 >= 4_480 {
                precondition(value == 0)
            } else {
                let tap = 3 * call + relative / 5_920
                peaks[tap] = max(peaks[tap], abs(value))
                if previous < 0 && value >= 0 { tones[tap] += 1 }
                if relative % 5_920 == 0 || relative % 5_920 == 4_479 { precondition(value == 0) }
            }
            previous = value
        }
        precondition(peaks.allSatisfy { (9_000...12_000).contains($0) })
        precondition(tones.allSatisfy { (300...580).contains($0) })
        for index in 0..<3 {
            precondition(tones[index + 6] < tones[index] && tones[index] < tones[index + 3])
        }
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let archive = MuseArchive(folder: folder)
        var notebook = MuseWorkspace(title: "Field tests")
        let text = FieldExample.annotation + " North pier."
        let item = MuseDelivery(kind: .audio, name: FieldExample.title, text: text, type: "com.microsoft.waveform-audio", bytes: wav)
        try archive.saveBytes(item)
        notebook.store(MuseCard(delivery: item), capture: true)
        try archive.save(notebook)
        let reopened = try archive.load()
        let recovered = try Data(contentsOf: archive.file(for: item.id))
        precondition(recovered == wav && reopened.inbox == [item.id] && reopened.outbox == [item.id])
        precondition(reopened.cards[item.id]?.kind == .audio && reopened.cards[item.id]?.text == text)
        precondition(reopened.search("north pier").first?.id == item.id)
        print("Verified six-second PCM memo, 96000 samples, nine tapered notes, text search and audio after reload")
        let original = archive.file(for: item.id)
        let copy = try RecordingFile.copy(from: original, title: item.name, annotation: text, type: item.type,
                                          suffix: "WAV", fromWorkspace: true, directory: folder)
        let other = try RecordingFile.copy(from: original, title: item.name, type: item.type,
                                           suffix: "wav", fromWorkspace: false, directory: folder)
        precondition(copy.url != original && copy.url != other.url && copy.url.pathExtension == "wav")
        precondition(copy.annotation == text && copy.title == item.name && copy.fromWorkspace)
        let working = try Data(contentsOf: copy.url)
        precondition(working == wav)
        copy.discard()
        let source = try Data(contentsOf: original)
        let separate = try Data(contentsOf: other.url)
        precondition(source == separate && source == wav && !FileManager.default.fileExists(atPath: copy.url.path))
        other.discard()
        for suffix in ["", ".wav", "../test", "a/b", "%2f", "unrecognizedsuffix"] {
            do {
                _ = try RecordingFile.copy(from: original, title: "Invalid", type: item.type, suffix: suffix,
                                           fromWorkspace: true, directory: folder)
                preconditionFailure("Accepted a non-extension as the recording format")
            } catch {}
        }
        for local in [false, true] {
            for ready in [false, true] {
                for access in OfflineSpeech.Permission.allCases {
                    let state = OfflineSpeech(local: local, available: ready, permission: access)
                    precondition((state == .ready) == (local && ready && access == .allowed))
                    precondition((state == .ask) == (local && ready && access == .unknown))
                    precondition((state.explanation != nil) == (!local || !ready || access == .denied))
                }
            }
        }
        for finished in [false, true] {
            for failed in [false, true] {
                let words = OfflineSpeech.proposal("  Test note\n", final: finished, failed: failed)
                precondition(words == (finished && !failed ? "Test note" : nil))
            }
        }
        precondition(OfflineSpeech.proposal(" \n ", final: true, failed: false) == nil)
        print("Verified recording copies, cleanup, 12 offline speech states and rejection of incomplete results")
    }
}
