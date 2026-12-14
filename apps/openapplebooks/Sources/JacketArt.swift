/// Choose the illustration once for both the drawing and its spoken description.
/// Imports have their own artwork, even when a filename matches a catalog title.
enum JacketArt: Equatable, Sendable {
    case austen(green: Bool)
    case alpine, eye
    case poem, story
    case recording(title: String)
    case lettering, publication

    init(id: String, title: String, audio: Bool, imported: Bool, poem: Bool, classics: Bool) {
        if imported {
            self = audio ? .recording(title: title) : .publication
        } else if id == "pride" || id == "prideAudio" {
            self = .austen(green: audio || classics)
        } else if audio {
            if poem { self = .poem }
            else if ["cat", "heart", "magi"].contains(id) { self = .story }
            else { self = .recording(title: title) }
        } else if id == "frankenstein" {
            self = classics ? .alpine : .eye
        } else if id == "gulliver" || id == "meditations" {
            self = .lettering
        } else {
            self = .publication
        }
    }

    var artworkDescription: String? {
        switch self {
        case .austen(true): "Jane Austen’s portrait against green leaves"
        case .austen(false): "Jane Austen’s portrait on a peach background"
        case .alpine: "A mountain landscape engraved in black and silver"
        case .eye: "A black eye on a bright green background"
        case let .recording(title): "Indigo waveform cover for \(title)"
        case .poem, .story, .lettering, .publication: nil
        }
    }
}
