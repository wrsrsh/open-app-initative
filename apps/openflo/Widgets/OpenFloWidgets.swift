import ActivityKit
import WidgetKit
import SwiftUI

@main struct OpenFloWidgetBundle:WidgetBundle {
    var body:some Widget { JournalShortcut(); CheckInLiveActivity() }
}

private let coral = Color(red:1,green:0.33,blue:0.47)
private let checkIn = URL(string:"openflo://checkin")!
private let newEntry = URL(string:"openflo://log")!
private let calendarURL = URL(string:"openflo://calendar")!

struct ReminderEntry:TimelineEntry {let date:Date}
struct ReminderProvider:TimelineProvider {
    func placeholder(in context:Context)->ReminderEntry { .init(date:.now) }
    func getSnapshot(in context:Context,completion:@escaping(ReminderEntry)->Void){completion(.init(date:.now))}
    func getTimeline(in context:Context,completion:@escaping(Timeline<ReminderEntry>)->Void){
        let now=Date.now
        let tomorrow=Calendar.current.dateInterval(of:.day,for:now)?.end ?? now.addingTimeInterval(86400)
        completion(.init(entries:[.init(date:now)],policy:.after(tomorrow)))
    }
}
struct JournalShortcut:Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind:"OpenFloShortcut",provider:ReminderProvider()){item in
            ShortcutCard(item:item).containerBackground(.background,for:.widget).widgetURL(newEntry)
        }
        .configurationDisplayName("Daily journal")
        .description("Open an entry or the calendar without displaying any journal data.")
        .supportedFamilies([.systemSmall,.systemMedium])
    }
}
private struct ShortcutCard:View {
    @Environment(\.widgetFamily) var family
    let item:ReminderEntry
    var body:some View {
        HStack {
            VStack(alignment:.leading,spacing:8) {
                Image(systemName:"leaf.fill").font(.title2).foregroundStyle(coral)
                Text("Take a moment\nto log your day").font(.subheadline.bold()).minimumScaleFactor(0.8)
                Text("Update").font(.caption.bold()).foregroundStyle(.white).padding(.horizontal,12).padding(.vertical,7).background(coral,in:.capsule)
            }.frame(maxWidth:.infinity,alignment:.leading)
            if family == .systemMedium { Link(destination:calendarURL) { month }.accessibilityLabel("Open calendar") }
        }
    }
    private var month:some View {
        let cal=Calendar.current
        let first=cal.dateInterval(of:.month,for:item.date)?.start ?? item.date
        let days=cal.range(of:.day,in:.month,for:item.date)?.count ?? 31
        let offset=(cal.component(.weekday,from:first)-cal.firstWeekday+7)%7
        let today=cal.component(.day,from:item.date)
        return VStack(spacing:1) {
            ForEach(-1..<6,id:\.self) {row in
                HStack(spacing:1) {
                    ForEach(0..<7,id:\.self){col in
                        let day=7*row+col-offset+1
                        let letter=cal.veryShortStandaloneWeekdaySymbols[(cal.firstWeekday+col-1)%7]
                        let isToday=day==today
                        Text(row == -1 ? letter : ((1...days).contains(day) ? String(day):""))
                            .font(.system(size:10,weight:.semibold)).frame(width:18,height:17)
                            .foregroundStyle(isToday ? Color.white:Color.primary)
                            .background(isToday ? Color.black:Color.clear,in:.circle)
                    }
                }
            }
        }
    }
}

struct CheckInLiveActivity:Widget {
    @ViewBuilder private func remaining(_ context:ActivityViewContext<CheckInAttributes>)->some View {
        if context.isStale { Text("Time’s up") }
        else { Text(timerInterval:context.attributes.start...context.state.finish,countsDown:true).monospacedDigit().lineLimit(1) }
    }
    private var battery:some View { Image(systemName:"battery.75percent").symbolRenderingMode(.palette).foregroundStyle(.green,.white) }
    var body:some WidgetConfiguration {
        ActivityConfiguration(for: CheckInAttributes.self) { context in
            HStack {
                VStack(alignment:.leading,spacing:7){
                    remaining(context).font(.title3.bold())
                    Text("A little time for yourself").font(.caption)
                    Text("Check in").font(.caption.bold()).foregroundStyle(.black).padding(.horizontal,10).padding(.vertical,6).background(.white,in:.capsule)
                }
                Spacer()
                battery.font(.system(size:63)).rotationEffect(.degrees(-15))
            }.foregroundStyle(.white).padding(18).activityBackgroundTint(Color(red:0.22,green:0.13,blue:0.38))
                .activitySystemActionForegroundColor(.white).widgetURL(checkIn)
        } dynamicIsland:{context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading){ battery.font(.largeTitle).padding(.leading,8) }
                DynamicIslandExpandedRegion(.center){
                    VStack(alignment:.leading) { remaining(context).bold(); Text("A little time for yourself").font(.caption) }
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Link(destination:checkIn) { Image(systemName:"arrow.right.circle.fill").foregroundStyle(coral).font(.largeTitle) }.accessibilityLabel("Check in")
                }
            } compactLeading:{ battery } compactTrailing:{ remaining(context).font(.caption2).frame(width:54) } minimal:{ battery }
                .widgetURL(checkIn).keylineTint(coral)
        }
    }
}
