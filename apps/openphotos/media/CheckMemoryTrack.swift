import Foundation

@main
struct CheckMemoryTrack {
    static func main() throws {
        let encoder = JSONEncoder(), decoder = JSONDecoder()
        for track in Music.builtIns {
            let original = try encoder.encode(track.id)
            let decoded = try decoder.decode(Music.self, from: original)
            let saved = try encoder.encode(decoded)
            precondition(original == saved && track == decoded)
        }
        let root = URL(fileURLWithPath: "/tmp/photo-test", isDirectory: true)
        let file = URL(fileURLWithPath: "/private/recordings/  Etude\n Nº2.2026.M4A")
        let song = try MemoryTrack(source: file, duration: 181.7)
        precondition(song.title == "Etude  Nº2.2026")
        precondition(song.timeLabel == "3:02")
        precondition(song.url(in: root).deletingLastPathComponent().path == root.path)
        precondition(song.url(in: root).pathExtension == "m4a")
        precondition(!song.url(in: root).path.contains("Etude"))
        let second = try MemoryTrack(source: file, duration: 0.75)
        precondition(second.url(in: root) != song.url(in: root))
        precondition(second.timeLabel == "0:01")
        let choices: [Music] = [.imported(song), .none, .imported(second), .BlueHour]
        let encoded = try encoder.encode(choices)
        precondition(!String(decoding: encoded, as: UTF8.self).contains("recordings"))
        let saved = try decoder.decode([Music].self, from: encoded)
        precondition(choices == saved)
        for duration in [-1.0, 0, .nan, .infinity, Double(Int.max)] {
            precondition((try? MemoryTrack(source: file, duration: duration)) == nil)
        }
        for unsupported in ["book.pdf", "song", "archive.zip", "file.mp3.exe"] {
            let url = root.appendingPathComponent(unsupported)
            precondition((try? MemoryTrack(source: url, duration: 120)) == nil)
        }
        let malicious = String(decoding: encoded, as: UTF8.self).replacingOccurrences(of: "m4a", with: "../mp3")
        precondition((try? decoder.decode([Music].self, from: Data(malicious.utf8))) == nil)
        print("Audio migration, mixed catalog, unique paths, invalid imports and duration checks passed")
    }
}
