import Foundation

enum Topic: String, CaseIterable, Codable, Identifiable {
    case meditate = "Meditate"
    case sleep = "Sleep"
    case breathe = "Breathe"
    case focus = "Focus"
    case move = "Move"
    case reflect = "Mental Health"

    var id: String { rawValue }
    var art: SceneArt {
        switch self {
        case .meditate: .glow
        case .sleep: .dream
        case .breathe: .sunrise
        case .focus: .bubbles
        case .move: .move
        case .reflect: .forest
        }
    }

    var goal: String {
        switch self {
        case .meditate: "Learn to meditate"
        case .sleep: "Sleep better"
        case .breathe: "Make time to pause"
        case .focus: "Improve my focus"
        case .move: "Move mindfully"
        case .reflect: "Understand my feelings"
        }
    }

    var intro: String {
        switch self {
        case .meditate: "Get to know your mind, one session at a time."
        case .sleep: "Settle into a story, some gentle music, or a quiet soundscape."
        case .breathe: "Give yourself a moment to notice your breath."
        case .focus: "Create a little room for what you want to do next."
        case .move: "Bring a little awareness to everyday movements."
        case .reflect: "Make space for what you’re feeling, whatever that might be."
        }
    }
}

enum SceneArt: String, CaseIterable {
    case glow, dream, sunrise, bubbles, move, forest
    case hill, harbor, train, mug, cloud, thought, blossom, book, path, evening
    case starlight, rain, river, bell, hands, radiance, orbit, grove, breath
}

enum Kind: String, CaseIterable {
    case meditation = "Meditation"
    case breathing = "Breathing exercise"
    case exercise = "Exercise"
    case sleepcast = "Sleepcast"
    case music = "Music"
    case soundscape = "Soundscape"
    case windDown = "Wind Down"
    case animation = "Animation"
    case podcast = "Podcast"

    var symbol: String {
        switch self {
        case .music: "music.note"
        case .soundscape: "speaker.wave.2.fill"
        case .sleepcast: "moon.stars.fill"
        case .breathing: "wind"
        case .animation: "play.rectangle.fill"
        case .podcast: "waveform"
        default: "headphones"
        }
    }
    var spoken: Bool { self != .music && self != .soundscape }
}

enum Backing: String, CaseIterable, Identifiable, Codable {
    case dawn, tide, rain, night, grove, haze
    var id: String { rawValue }
    var title: String {
        switch self {
        case .dawn: "Morning bells"
        case .tide: "Waves"
        case .rain: "Rainfall"
        case .night: "Starlight"
        case .grove: "Forest keys"
        case .haze: "Soft strings"
        }
    }
    var file: String { "bed_" + rawValue }
}

struct Practice: Identifiable, Hashable {
    let id: String
    let title: String
    let kind: Kind
    let topic: Topic
    let art: SceneArt
    let bed: Backing
    let minutes: [Int]
    let about: String

    init(_ id: String, _ title: String, _ kind: Kind, _ topic: Topic,
         _ art: SceneArt, _ bed: Backing, _ minutes: [Int], _ about: String) {
        self.id = id
        self.title = title
        self.kind = kind
        self.topic = topic
        self.art = art
        self.bed = bed
        self.minutes = minutes
        self.about = about
    }

    var length: String {
        if minutes.count == 1 { return "\(minutes[0]) min" }
        return "\(minutes[0])–\(minutes[minutes.count - 1]) min"
    }

    var detail: String { "\(kind.rawValue) • \(length)" }
    var dark: Bool { topic == .sleep }
    var cues: [Cue] { Library.narration[id] ?? [] }
    var alternateCues: [Cue] { Library.alternate[id] ?? cues }
    var files: [String] { (cues + alternateCues).map(\.file) + [bed.file] }
    var bytes: Int64 {
        files.compactMap { Library.audio($0) }
            .compactMap { try? $0.resourceValues(forKeys: [.fileSizeKey]).fileSize }
            .reduce(Int64(0)) { $0 + Int64($1) }
    }
}

struct Cue: Decodable {
    let file: String
    let text: String
    let seconds: Double
}

struct Pathway: Identifiable, Hashable {
    let id: String
    let title: String
    let subtitle: String
    let art: SceneArt
    let sessions: [String]
    var practices: [Practice] { Library.list(sessions) }
}

enum Library {
    static let entries: [Practice] = [
        Practice("perspective", "Perspective", .meditation, .meditate, .glow, .dawn, [3, 5, 10, 15, 20],
                 "Take a moment to notice what changes when you widen your attention."),
        Practice("anxious", "Managing Anxious Moments", .meditation, .reflect, .sunrise, .grove, [3, 5, 8],
                 "Notice the details of the room around you in this short, guided pause."),
        Practice("porch", "Cabin Porch", .sleepcast, .sleep, .dream, .rain, [10, 20, 45],
                 "Spend an evening on a quiet porch while a small rainstorm wanders through the valley."),
        Practice("reset", "Pause With 5 Calming Breaths", .breathing, .breathe, .blossom, .dawn, [1],
                 "Pause for a minute with a flower in bloom. Listen and breathe at a pace that feels easy for you."),
        Practice("glass", "How Glass Is Reborn", .animation, .meditate, .bubbles, .dawn, [3, 5, 7],
                 "A morning reflection on starting again, inspired by the colors in a kitchen window."),
        Practice("reframe", "A Different Way to Begin", .podcast, .reflect, .orbit, .grove, [4],
                 "An audio essay about an unfinished sketchbook, starting again, and the value of a first draft."),
        Practice("garden", "The Garden Between Us", .podcast, .reflect, .grove, .dawn, [4],
                 "A small story about the everyday work of being a neighbor."),
        Practice("breath", "Breathe", .breathing, .breathe, .breath, .dawn, [1, 2, 3],
                 "Follow a few easy breaths with a gentle visual guide. There’s no need to match the pace."),
        Practice("morning", "The Wake Up", .animation, .meditate, .sunrise, .dawn, [1, 3],
                 "Start with a patch of light. Notice its edges as the day unfolds around you."),
        Practice("arrive", "Arriving in the Moment", .meditation, .meditate, .hill, .grove, [3, 5, 10],
                 "Get comfortable and let the sounds and sensations around you bring you into the present."),
        Practice("listening", "Listening In", .meditation, .meditate, .bell, .tide, [3, 5, 10],
                 "Listen for the quietest sound in the room. A few minutes of listening, close up and far away."),
        Practice("thoughts", "Letting Go of Thoughts", .meditation, .meditate, .thought, .tide, [3, 5, 10],
                 "Watch thoughts float downstream and practice coming back when one carries you away."),
        Practice("kindness", "A Little Kindness", .meditation, .reflect, .blossom, .grove, [3, 5, 10],
                 "Bring something you appreciate to mind, then offer a little of that same attention to yourself."),
        Practice("break", "Taking a Break", .exercise, .breathe, .mug, .dawn, [1, 3, 5],
                 "In between meetings or everyday tasks, take a minute to pause and notice what’s here."),
        Practice("focus", "One Thing at a Time", .meditation, .focus, .book, .haze, [3, 5, 10],
                 "Set distractions aside for a little while. Choose one small step to begin your next task."),
        Practice("walk", "A Mindful Walk", .exercise, .move, .path, .grove, [3, 5, 10],
                 "Feel your feet meet the ground. Choose a clear, familiar place and stay aware of your surroundings."),
        Practice("stretch", "Mindful Hands", .exercise, .move, .hands, .dawn, [1, 3, 5],
                 "Explore the difference between stillness and movement, starting with your fingertips."),
        Practice("weather", "Inner Weather", .meditation, .reflect, .cloud, .tide, [3, 5, 10],
                 "What’s the weather like inside? Make room for all the different feelings that show up."),
        Practice("evening", "A Moment to Keep", .meditation, .reflect, .evening, .night, [3, 5, 10],
                 "Choose a small memory from your day to revisit before the evening draws to a close."),
        Practice("tea", "A Cup of Tea", .exercise, .meditate, .mug, .grove, [1, 3, 5],
                 "Get to know a familiar drink through touch, sound, and taste."),
        Practice("harbor", "The Sleepy Harbor", .sleepcast, .sleep, .harbor, .tide, [3, 10, 20, 45],
                 "Visit a seaside village at dusk, where a cat dozes on a bench and boats rock gently in the tide."),
        Practice("train", "Midnight Express", .sleepcast, .sleep, .train, .night, [3, 10, 20, 45],
                 "Watch the moon follow a winding river from your seat in a quiet railway carriage."),
        Practice("unwind", "Leaving the Day Behind", .windDown, .sleep, .dream, .night, [3, 5, 10],
                 "Settle into a comfortable spot and imagine putting the day’s unfinished tasks away until tomorrow."),
        Practice("starlight", "Drift into Sleep", .soundscape, .sleep, .starlight, .night, [45, 480],
                 "Follow a few slow notes across the night sky, with soft strings and distant bells."),
        Practice("rain", "Rain on the Roof", .soundscape, .sleep, .rain, .rain, [10, 20, 45, 480],
                 "Settle in under a soft blanket of sound as a steady rain falls overhead."),
        Practice("ocean", "Evening Tide", .soundscape, .sleep, .river, .tide, [10, 20, 45, 480],
                 "Listen to the tide rolling in and out along an empty beach."),
        Practice("grove", "Keys in the Trees", .music, .focus, .grove, .grove, [10, 25, 45, 90],
                 "A gentle bell motif moves among warm chords, with space to read or work."),
        Practice("haze", "Get into Focus", .soundscape, .focus, .radiance, .haze, [45, 480],
                 "Listen to a slowly shifting chord with soft movement underneath. No narration or percussion."),
        Practice("dawn", "First Light", .music, .focus, .orbit, .dawn, [5, 10, 25, 45],
                 "A simple pattern of chimes for a new morning or a fresh start.")
    ]

    static let courses: [Pathway] = [
        Pathway(id: "basics", title: "Learn the Basics of Meditation",
                subtitle: "Learn to meditate by exploring the body, listening to sounds, and noticing thoughts.",
                art: .glow, sessions: ["arrive", "listening", "thoughts", "breath", "weather", "perspective", "kindness", "break", "tea", "evening"]),
        Pathway(id: "everyday", title: "Mindfulness in Daily Life",
                subtitle: "Turn small, familiar moments in your day into opportunities to pause.",
                art: .mug, sessions: ["break", "tea", "stretch", "walk"]),
        Pathway(id: "feelings", title: "Making Space for Feelings",
                subtitle: "Notice how you feel, be kind to yourself, and choose one moment to keep.",
                art: .blossom, sessions: ["weather", "kindness", "evening"])
    ]

    static let programs: [Pathway] = [
        Pathway(id: "sleepplan", title: "Finding Your Best Sleep",
                subtitle: "Explore a bedtime routine, make space to unwind, and choose the sounds you want to carry into the night.",
                art: .dream, sessions: ["unwind", "evening", "rain", "harbor", "train", "starlight"]),
        Pathway(id: "balance", title: "Understanding Your Mood",
                subtitle: "Notice your own patterns through brief guided practices in kindness and reflection.",
                art: .blossom, sessions: ["weather", "kindness", "thoughts", "tea", "evening", "perspective"]),
        Pathway(id: "stress", title: "Managing Stress",
                subtitle: "Practice simple ways to pause in the middle of a busy day.",
                art: .forest, sessions: ["break", "breath", "arrive", "walk", "stretch", "focus"])
    ]

    static let narration = readCues("narration")
    static let alternate = readCues("alternate")
    private static func readCues(_ name: String) -> [String: [Cue]] {
        guard let url = Bundle.main.url(forResource: name, withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let cues = try? JSONDecoder().decode([String: [Cue]].self, from: data)
        else { return [:] }
        return cues
    }

    static func audio(_ id: String) -> URL? {
        Bundle.main.url(forResource: id, withExtension: "m4a")
    }
    static func find(_ id: String) -> Practice? { entries.first { $0.id == id } }
    static func list(_ ids: [String]) -> [Practice] { ids.compactMap(find) }
    static func items(_ topic: Topic) -> [Practice] { entries.filter { $0.topic == topic } }
    static func featured(_ topic: Topic) -> Practice {
        switch topic {
        case .meditate: find("arrive")!
        case .sleep: find("harbor")!
        case .focus: find("haze")!
        default: items(topic)[0]
        }
    }
}
