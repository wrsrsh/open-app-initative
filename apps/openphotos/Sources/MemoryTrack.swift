import Foundation

// The filename comes only from the generated ID and the validated audio format.
// Never embed a picked URL, bookmark or the user's original filename in a path.
struct MemoryTrack: Codable, Identifiable, Hashable, Sendable {
    enum Format: String, Codable, Sendable, CaseIterable {
        case aac, aif, aiff, caf, m4a, mp3, m4b, wav, wave, flac, mp4
    }

    enum Invalid: LocalizedError {
        case format, duration
        var errorDescription: String? {
            switch self {
            case .format: "Choose an unprotected audio file such as M4A, MP3 or WAV."
            case .duration: "This recording contains no playable audio."
            }
        }
    }

    let id: UUID
    let title: String
    let format: Format
    let seconds: Double

    init(source: URL, duration: Double) throws {
        guard let fileType = Format(rawValue: source.pathExtension.lowercased()) else { throw Invalid.format }
        guard duration > 0, duration.isFinite, duration < Double(Int.max) else { throw Invalid.duration }
        let name = source.deletingPathExtension().lastPathComponent
            .components(separatedBy: .newlines).joined(separator: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        title = name.isEmpty ? "Recording" : String(name.prefix(180))
        format = fileType
        seconds = duration
        id = UUID()
    }

    func url(in folder: URL) -> URL {
        folder.appendingPathComponent("soundtrack-\(id.uuidString)").appendingPathExtension(format.rawValue)
    }

    var timeLabel: String {
        guard seconds.isFinite, seconds > 0, seconds < Double(Int.max) else { return "Audio file" }
        let duration = Int(seconds.rounded())
        let minutes = duration / 60
        let remainder = duration % 60
        return "\(minutes):" + (remainder < 10 ? "0" : "") + "\(remainder)"
    }
}

enum Music: Identifiable, Hashable, Codable, Sendable {
    case none, Stillwater, Footsteps, BlueHour
    case imported(MemoryTrack)

    static let builtIns: [Self] = [.none, .Stillwater, .Footsteps, .BlueHour]

    var id: String {
        switch self {
        case .none: "none"
        case .Stillwater: "Stillwater"
        case .Footsteps: "Footsteps"
        case .BlueHour: "BlueHour"
        case .imported(let track): track.id.uuidString
        }
    }

    var label: String {
        switch self {
        case .none: "No Music"
        case .BlueHour: "Blue Hour"
        case .imported(let track): track.title
        default: id
        }
    }

    var detail: String {
        switch self {
        case .none: "Hear just the videos"
        case .Stillwater: "Warm · 72 BPM"
        case .Footsteps: "Bright · 100 BPM"
        case .BlueHour: "Reflective · 84 BPM"
        case .imported(let track): "Imported · \(track.timeLabel)"
        }
    }

    init(from decoder: Decoder) throws {
        let data = try decoder.singleValueContainer()
        // Existing albums store the bundled track's identifier as a single string.
        if let key = try? data.decode(String.self) {
            guard let value = Self.builtIns.first(where: { $0.id == key }) else {
                throw DecodingError.dataCorruptedError(in: data, debugDescription: "Unknown music title")
            }
            self = value
        } else {
            self = .imported(try data.decode(MemoryTrack.self))
        }
    }

    func encode(to encoder: Encoder) throws {
        var data = encoder.singleValueContainer()
        if case .imported(let track) = self {
            try data.encode(track)
        } else {
            try data.encode(id)
        }
    }
}
