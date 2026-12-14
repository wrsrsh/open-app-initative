import Foundation

/// An imported recording has its own short-lived file. Playback and
/// transcription can outlive the file picker or the original card.
struct RecordingFile {
    let url: URL
    let title: String
    let annotation: String
    let type: String
    let fromWorkspace: Bool

    static func copy(from source: URL, title: String, annotation: String = "",
                     type: String, suffix: String, fromWorkspace: Bool,
                     directory: URL = FileManager.default.temporaryDirectory) throws -> Self {
        guard source.isFileURL, !type.isEmpty, (1...14).contains(suffix.utf8.count),
              suffix.utf8.allSatisfy({ (48...57).contains($0) || (65...90).contains($0) ||
                                        (97...122).contains($0) }) else {
            throw CocoaError(.fileReadUnsupportedScheme)
        }
        let data = try MuseDocument.contents(of: source)
        let file = directory.appendingPathComponent(UUID().uuidString + "." + suffix.lowercased())
        try data.write(to: file, options: [.atomic])
        return RecordingFile(url: file, title: title, annotation: annotation,
                             type: type, fromWorkspace: fromWorkspace)
    }

    func discard() { try? FileManager.default.removeItem(at: url) }
}

enum OfflineSpeech: Equatable {
    enum Permission: CaseIterable { case unknown, allowed, denied }
    case noLanguageModel, serviceUnavailable, denied, ask, ready

    init(local: Bool, available: Bool, permission: Permission) {
        if !local { self = .noLanguageModel }
        else if permission == .denied { self = .denied }
        else if !available { self = .serviceUnavailable }
        else if permission == .unknown { self = .ask }
        else { self = .ready }
    }

    var explanation: String? {
        switch self {
        case .noLanguageModel: "Offline transcription is unavailable for this language or device."
        case .serviceUnavailable: "Offline transcription is temporarily unavailable. Try again later."
        case .denied: "Speech access is off. Allow it in Settings to use offline transcription."
        case .ask, .ready: nil
        }
    }

    /// An existing annotation remains editable until the user chooses to
    /// replace it. Ignore partial and failed recognition callbacks entirely.
    static func proposal(_ text: String?, final: Bool, failed: Bool) -> String? {
        guard final, !failed, let text else { return nil }
        let words = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return words.isEmpty ? nil : words
    }
}
