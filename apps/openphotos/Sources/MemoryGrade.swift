import Foundation

enum Look: String, Codable, Hashable, CaseIterable, Identifiable, Sendable {
    case original = "Original", vivid = "Vivid", vividWarm = "Vivid Warm", vividCool = "Vivid Cool"
    case dramatic = "Dramatic", dramaticWarm = "Dramatic Warm", dramaticCool = "Dramatic Cool"
    case mono = "Mono", silvertone = "Silvertone", noir = "Noir"
    case fade = "Fade", warmFade = "Warm Fade", coolFade = "Cool Fade"
    var id: Self { self }

    static let adjustments: [Look] = [
        .original, .vivid, .vividWarm, .vividCool, .dramatic, .dramaticWarm, .dramaticCool, .mono, .silvertone, .noir
    ]
}

/// Memory looks are a second, temporary treatment. Use a linear-light black
/// point and gain instead of replacing a photo's own filter and strength.
struct MemoryGrade: Equatable, Sendable {
    enum Film: Equatable, Sendable { case mono, tonal, noir }
    var saturation: Double = 1
    var gain: Double = 1
    var black: Double = 0
    var kelvin: Double = 6500
    var film: Film?

    // CIColorControls pivots contrast around 0.5.
    var brightness: Double { black + 0.5 * (gain - 1) }
    static let backdropSaturation = 0.54
    static let backdropShade = 0.16

    init?(_ look: Look) {
        switch look {
        case .original: return nil
        case .mono: film = .mono; gain = 0.91; black = 0.045
        case .silvertone: film = .tonal
        case .noir: film = .noir
        case .vivid, .vividWarm, .vividCool:
            saturation = 1.17
            gain = 1.10
        case .dramatic, .dramaticWarm, .dramaticCool:
            saturation = 0.88
            gain = 1.13
            black = -0.007
        case .fade, .warmFade, .coolFade:
            saturation = 0.81
            gain = 0.89
            black = 0.048
        }
        switch look {
        case .vividWarm, .dramaticWarm, .warmFade: kelvin = 7500
        case .vividCool, .dramaticCool, .coolFade: kelvin = 5620
        default: break
        }
    }
}
