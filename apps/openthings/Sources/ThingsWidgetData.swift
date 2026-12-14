import Foundation

struct ThingsWidgetData: Codable, Equatable, Sendable {
    struct Row: Codable, Equatable, Identifiable, Sendable {
        var id: UUID
        var title: String
        var due: Bool
        var evening: Bool
    }

    struct Day: Codable, Equatable, Sendable {
        var date: Date
        var count: Int
        var urgent: Int
        var rows: [Row]
    }

    static let kind = "OpenThings.Today"
    static let group = "group.org.openapps.OpenThings"
    static let storageKey = "today-v1"

    var days: [Day]

    func summary(at date: Date, calendar: Calendar = .current) -> Day? {
        days.first { calendar.isDate($0.date, inSameDayAs: date) }
    }

    static func sample(at date: Date = Date()) -> Day {
        Day(date: date, count: 7, urgent: 1, rows: [
            Row(id: UUID(), title: "Borrow Emma’s travel guide", due: false, evening: false),
            Row(id: UUID(), title: "Finish expense report", due: true, evening: false),
            Row(id: UUID(), title: "Confirm conference call", due: false, evening: false),
            Row(id: UUID(), title: "Organize team lunch", due: false, evening: false),
            Row(id: UUID(), title: "Pack for the field trip", due: false, evening: true)
        ])
    }

    enum Route: Equatable, Sendable {
        case today, add, item(UUID)

        var url: URL {
            switch self {
            case .today: URL(string: "openthings://today")!
            case .add: URL(string: "openthings://add")!
            case .item(let id): URL(string: "openthings://todo/\(id.uuidString)")!
            }
        }

        init?(url: URL) {
            guard let value = URLComponents(url: url, resolvingAgainstBaseURL: false),
                  value.scheme == "openthings", value.port == nil, value.user == nil, value.password == nil,
                  value.fragment == nil, value.query == nil else { return nil }
            switch value.host {
            case "today" where value.path.isEmpty: self = .today
            case "add" where value.path.isEmpty: self = .add
            case "todo":
                guard value.percentEncodedPath.count == 37, value.path.first == "/",
                      let id = UUID(uuidString: String(value.path.dropFirst())) else { return nil }
                self = .item(id)
            default: return nil
            }
        }
    }

    #if os(iOS)
    private static var sharedDefaults: UserDefaults? {
        guard FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: group) != nil else { return nil }
        return UserDefaults(suiteName: group)
    }

    static func load() -> Self? {
        guard let data = sharedDefaults?.data(forKey: storageKey) else { return nil }
        return try? JSONDecoder().decode(Self.self, from: data)
    }

    static func publish(_ projection: Self?) -> Bool {
        guard let sharedDefaults, load() != projection else { return false }
        if let projection {
            guard let data = try? JSONEncoder().encode(projection) else { return false }
            sharedDefaults.set(data, forKey: storageKey)
        } else { sharedDefaults.removeObject(forKey: storageKey) }
        return true
    }
    #endif
}

#if canImport(SwiftUI)
import SwiftUI

struct ThingsTodayFace: View {
    var summary: ThingsWidgetData.Day?
    var small: Bool
    var activate: ((ThingsWidgetData.Route) -> Void)?

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 5) {
                Image(systemName: "star.fill").foregroundStyle(.yellow)
                Text("Today").font(.headline.bold())
                Spacer(minLength: 0)
                if let summary, summary.urgent > 0 {
                    Text(String(summary.urgent)).font(.caption2.bold()).foregroundStyle(.white)
                        .frame(minWidth: 17, minHeight: 17).background(.pink, in: Capsule())
                }
                if let summary { Text(String(summary.count)).font(.caption).foregroundStyle(.secondary) }
            }
            if let summary {
                if summary.count == 0 {
                    Spacer()
                    Text("All clear").font(.caption).foregroundStyle(.secondary)
                } else {
                    ForEach(summary.rows.prefix(small ? 3 : 4)) { row in
                        target(.item(row.id)) {
                            HStack(spacing: 5) {
                                Image(systemName: "square").foregroundStyle(.secondary)
                                if row.evening { Image(systemName: "moon.fill").foregroundStyle(.indigo) }
                                Text(row.title).lineLimit(1).foregroundStyle(.primary)
                                Spacer(minLength: 0)
                                if row.due { Image(systemName: "flag.fill").font(.caption2).foregroundStyle(.pink) }
                            }.font(.system(size: small ? 12.5 : 14))
                        }.accessibilityIdentifier("widget." + row.title)
                    }
                }
                Spacer(minLength: 0)
                HStack {
                    let remaining = summary.count - min(summary.rows.count, small ? 3 : 4)
                    if remaining > 0 { Text("+ \(remaining) more").font(.caption).foregroundStyle(.secondary) }
                    Spacer()
                    target(.add) { Image(systemName: "plus.circle.fill").font(.title3).foregroundStyle(.blue) }
                        .accessibilityLabel("New To-Do")
                }
            } else {
                Text("Open Things and turn on Today Widget in Settings.")
                    .font(.caption).foregroundStyle(.secondary)
                Spacer(minLength: 0)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    @ViewBuilder private func target<Content: View>(_ route: ThingsWidgetData.Route,
                                                    @ViewBuilder label: () -> Content) -> some View {
        if let activate { Button { activate(route) } label: { label() }.buttonStyle(.plain) }
        else { Link(destination: route.url) { label() } }
    }
}
#endif
