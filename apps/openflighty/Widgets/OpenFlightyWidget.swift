import SwiftUI
import WidgetKit
import ActivityKit

private struct FlightEntry: TimelineEntry {
    let date: Date
    let item: FlightGlance?
}

private struct FlightTimeline: TimelineProvider {
    func placeholder(in context: Context) -> FlightEntry {
        let now = Date()
        return FlightEntry(date: now, item: .example(.flight, at: now))
    }

    func getSnapshot(in context: Context, completion: @escaping (FlightEntry) -> Void) {
        if context.isPreview { completion(placeholder(in: context)) }
        else { completion(FlightEntry(date: Date(), item: FlightGlance.Storage.shared?.load())) }
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<FlightEntry>) -> Void) {
        let now = Date()
        guard let item = FlightGlance.Storage.shared?.load() else {
            completion(Timeline(entries: [FlightEntry(date: now, item: nil)], policy: .never))
            return
        }
        let entries = item.timeline(after: now).map { date in
            FlightEntry(date: date, item: date >= item.arrival.addingTimeInterval(900) ? nil : item)
        }
        completion(Timeline(entries: entries, policy: .never))
    }
}

private struct FlightFace: View {
    @Environment(\.widgetFamily) private var family
    let entry: FlightEntry
    var body: some View {
        Group {
            if let item = entry.item {
                if family == .accessoryRectangular {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(item.number + "  ·  " + item.phase(entry.date)).font(.caption.weight(.bold))
                        Text(item.from + " → " + item.to + "   " + item.clock(entry.date < item.departure))
                            .font(.subheadline.weight(.semibold))
                        Text(item.stale(entry.date) ? "Stale update" : item.gate.isEmpty ? "Gate pending" : "Gate " + item.gate)
                            .font(.caption)
                    }.lineLimit(1).minimumScaleFactor(0.8)
                } else {
                    FlightGlanceCard(item: item, date: entry.date, compact: family == .systemSmall)
                }
            } else {
                VStack(alignment: .leading, spacing: 7) {
                    Label("OpenFlighty", systemImage: "airplane").font(.headline)
                    Text("Choose a flight in the app to start tracking.").font(.caption).lineLimit(3)
                }.foregroundStyle(.white)
            }
        }
        .privacySensitive(entry.item != nil)
        .widgetURL(entry.item?.url)
        .containerBackground(for: .widget) { Color(red: 0.055, green: 0.085, blue: 0.14) }
    }
}

private struct FlightWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: FlightGlance.widgetKind, provider: FlightTimeline()) { FlightFace(entry: $0) }
            .configurationDisplayName("Tracked flight")
            .description("The gate, airport times and progress of a flight you choose.")
            .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular])
    }
}

private struct FlightActivityWidget: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: FlightAttributes.self) { context in
            FlightGlanceCard(item: context.state, date: Date(), live: true)
                .padding(.horizontal, 18).padding(.vertical, 13)
                .activityBackgroundTint(Color(red: 0.055, green: 0.085, blue: 0.14))
                .activitySystemActionForegroundColor(.white)
                .widgetURL(context.state.url)
        } dynamicIsland: { context in
            let item = context.state
            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Label(item.number, systemImage: "airplane").font(.headline).lineLimit(1)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Text(item.gate.isEmpty ? "Gate pending" : "Gate " + item.gate)
                        .foregroundStyle(.yellow).font(.headline).lineLimit(1)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    VStack(spacing: 7) {
                        HStack {
                            Text(item.from + "  " + item.clock(true))
                            Spacer()
                            Text(context.isStale ? "Stale" : item.phase(Date())).font(.caption).foregroundStyle(.cyan)
                            Spacer()
                            Text(item.to + "  " + item.clock(false))
                        }.font(.subheadline.weight(.semibold))
                        ProgressView(timerInterval: item.departure...item.arrival, countsDown: false)
                            .tint(.cyan).labelsHidden()
                    }.padding(7)
                }
            } compactLeading: {
                Label(item.from, systemImage: "airplane").foregroundStyle(.cyan).font(.caption.weight(.semibold))
            } compactTrailing: {
                Text(context.isStale ? "Stale" : Date() < item.departure && !item.gate.isEmpty ? item.gate : item.to)
                    .font(.caption.weight(.bold)).lineLimit(1)
            } minimal: {
                Image(systemName: context.isStale ? "clock.badge.exclamationmark" : "airplane").foregroundStyle(.cyan)
            }
            .widgetURL(item.url)
            .keylineTint(.cyan)
        }
    }
}

@main
struct OpenFlightyWidget: WidgetBundle {
    var body: some Widget {
        FlightWidget()
        FlightActivityWidget()
    }
}
