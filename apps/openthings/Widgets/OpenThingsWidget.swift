import SwiftUI
import WidgetKit

private struct TodayEntry: TimelineEntry {
    var date: Date
    var summary: ThingsWidgetData.Day?
}

private struct TodayProvider: TimelineProvider {
    func placeholder(in context: Context) -> TodayEntry { TodayEntry(date: .now, summary: ThingsWidgetData.sample()) }

    func getSnapshot(in context: Context, completion: @escaping (TodayEntry) -> Void) {
        let date = Date()
        completion(TodayEntry(date: date, summary: context.isPreview ? ThingsWidgetData.sample(at: date) :
                                ThingsWidgetData.load()?.summary(at: date)))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<TodayEntry>) -> Void) {
        let now = Date()
        let data = ThingsWidgetData.load()
        var entries = [TodayEntry(date: now, summary: data?.summary(at: now))]
        if let data {
            entries += data.days.filter { $0.date > now }.map { TodayEntry(date: $0.date, summary: $0) }
        }
        let next = Calendar.current.date(byAdding: .day, value: 1,
                                         to: Calendar.current.startOfDay(for: entries.last?.date ?? now))
        completion(Timeline(entries: entries, policy: .after(next ?? now.addingTimeInterval(86400))))
    }
}

private struct TodayEntryView: View {
    @Environment(\.widgetFamily) private var family
    let entry: TodayEntry
    var body: some View {
        Group {
            switch family {
            case .accessoryCircular:
                ZStack {
                    AccessoryWidgetBackground()
                    VStack(spacing: 1) {
                        Image(systemName: "star.fill").font(.caption)
                        Text(String(entry.summary?.count ?? 0)).font(.headline)
                    }
                }
            case .accessoryRectangular:
                VStack(alignment: .leading, spacing: 3) {
                    Label("Today · \(entry.summary?.count ?? 0)", systemImage: "star.fill").font(.headline)
                    ForEach((entry.summary?.rows ?? []).prefix(2)) { row in
                        Label(row.title, systemImage: "square").font(.caption).lineLimit(1)
                    }
                }
            default: ThingsTodayFace(summary: entry.summary, small: family == .systemSmall)
            }
        }
        .privacySensitive(entry.summary != nil)
        .widgetURL(ThingsWidgetData.Route.today.url)
        .containerBackground(for: .widget) { Color(uiColor: .systemBackground) }
    }
}

@main
struct OpenThingsWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: ThingsWidgetData.kind, provider: TodayProvider()) { entry in
            TodayEntryView(entry: entry)
        }
        .configurationDisplayName("Today")
        .description("View your to-dos for today. Enable Today Widget in OpenThings Settings to share task titles.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryCircular, .accessoryRectangular])
    }
}
