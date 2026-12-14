import SwiftUI
import WidgetKit

struct TinyLesson: TimelineEntry {
    let date: Date
    let local: String
    let meaning: String
    let flag: String
    let illustration: String

    static func on(_ date: Date) -> TinyLesson {
        let day = Calendar.current.ordinality(of: .day, in: .era, for: date) ?? 1
        let languages = StudyLanguage.allCases
        let language = languages[day % languages.count]
        let units = MiniUnit.lessons(for: language)
        let unit = units[(day / languages.count) % units.count]
        let prompt = unit.phrases[(day / (languages.count * units.count)) % unit.phrases.count]
        return TinyLesson(date: date, local: prompt.display, meaning: prompt.english, flag: language.flag,
                          illustration: prompt.symbol)
    }
}

struct PhraseTimeline: TimelineProvider {
    func placeholder(in context: Context) -> TinyLesson { .on(Date()) }
    func getSnapshot(in context: Context, completion: @escaping (TinyLesson) -> Void) { completion(.on(Date())) }
    func getTimeline(in context: Context, completion: @escaping (Timeline<TinyLesson>) -> Void) {
        let now = Date()
        let start = Calendar.current.startOfDay(for: now)
        let later = (1...3).compactMap { Calendar.current.date(byAdding: .day, value: $0, to: start) }
        let schedule = ([now] + later).map(TinyLesson.on)
        completion(Timeline(entries: schedule, policy: .atEnd))
    }
}

struct VocabularyCard: View {
    var entry: TinyLesson
    @Environment(\.widgetFamily) private var family
    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 5) {
                HStack {
                    Text(entry.flag)
                    Spacer()
                    if family == .systemSmall { Text(entry.illustration) }
                }.font(.title3)
                Spacer(minLength: 5)
                Text(entry.local).font(.system(.title3, design: .rounded, weight: .black))
                    .lineLimit(2).minimumScaleFactor(0.73)
                Text(entry.meaning).font(.system(.callout, design: .rounded)).lineLimit(2).minimumScaleFactor(0.78)
                    .foregroundStyle(.secondary)
            }
            if family == .systemMedium { Text(entry.illustration).font(.system(size: 61)).padding(.horizontal, 11) }
        }.containerBackground(for: .widget) {
            LinearGradient(colors: [Color.green.opacity(0.18), Color.mint.opacity(0.07)],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
        }
    }
}

@main
struct OpenDuolingoWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "OpenDuolingo.phrase", provider: PhraseTimeline()) { entry in
            VocabularyCard(entry: entry)
        }.configurationDisplayName("Practice a word")
            .description("A new word or phrase from one of seven languages, every day. Tap to open your course.")
            .supportedFamilies([.systemSmall, .systemMedium])
    }
}
