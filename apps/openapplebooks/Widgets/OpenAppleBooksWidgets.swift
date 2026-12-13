import SwiftUI
import WidgetKit

private struct ReadingEntry: TimelineEntry {
    let date: Date
    let summary: ReadingWidgetModel?
}

private struct ReadingProvider: TimelineProvider {
    func placeholder(in context: Context) -> ReadingEntry {
        ReadingEntry(date: .now, summary: .sample())
    }

    func getSnapshot(in context: Context, completion: @escaping (ReadingEntry) -> Void) {
        let summary = context.isPreview ? ReadingWidgetModel.sample() : ReadingWidgetModel.load()
        completion(ReadingEntry(date: .now, summary: summary))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<ReadingEntry>) -> Void) {
        let date = Date()
        let calendar = Calendar.current
        let tomorrow = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: date))
            ?? date.addingTimeInterval(86400)
        let summary = ReadingWidgetModel.load()
        let midnight = ReadingEntry(date: tomorrow, summary: summary)
        completion(Timeline(entries: [.init(date: date, summary: summary), midnight], policy: .atEnd))
    }
}

private struct ReadingEntryView: View {
    @Environment(\.widgetFamily) private var family
    let entry: ReadingEntry

    private var size: ReadingWidgetSize {
        family == .systemLarge ? .large : family == .systemMedium ? .medium : .small
    }

    var body: some View {
        let route = entry.summary?.items.first.map { ReadingWidgetModel.Route.resume($0.id) } ?? .home
        ReadingWidgetFace(model: entry.summary, size: size, date: entry.date)
            .privacySensitive(entry.summary != nil)
            .containerBackground(for: .widget) { ReadingWidgetGradient() }
            .widgetURL(route.url)
    }
}

@main
struct OpenAppleBooksWidgets: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: ReadingWidgetModel.kind, provider: ReadingProvider()) { entry in
            ReadingEntryView(entry: entry)
        }
        .configurationDisplayName("Continue Reading")
        .description("See today’s goal and get back to a book. Enable progress in Reading Widgets to share your reading activity.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
        .contentMarginsDisabled()
    }
}
