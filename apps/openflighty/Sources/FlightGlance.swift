import Foundation

/// Only these fields may leave the app's private archive for a widget or activity.
struct FlightGlance: Codable, Hashable, Sendable, Identifiable {
    static let group = "group.org.openapps.OpenFlighty"
    static let widgetKind = "OpenFlighty.TrackedFlight"
    static let freshFor: TimeInterval = 1200

    let id: UUID
    let number: String
    let from: String
    let to: String
    let fromName: String
    let toName: String
    let originZone: String
    let destinationZone: String
    var gate: String
    var departure: Date
    var arrival: Date
    var report: Date?
    var status: String?
    let delayed: Bool
    let sample: Bool
    var url: URL? { URL(string: "openflighty://trip/" + id.uuidString) }
    var staleDate: Date? { report?.addingTimeInterval(Self.freshFor) }

    static func tripID(_ url: URL) -> UUID? {
        guard url.scheme == "openflighty", url.host == "trip", url.pathComponents.count == 2,
              url.user == nil, url.password == nil, url.query == nil, url.fragment == nil else { return nil }
        return UUID(uuidString: url.lastPathComponent)
    }

    func stale(_ now: Date) -> Bool { staleDate.map { now >= $0 } ?? false }

    func phase(_ now: Date) -> String {
        if let status, ["Cancelled", "Diverted", "Landed"].contains(status) { return status }
        if status == "In Flight" && !stale(now) { return "In Flight" }
        if now >= arrival { return "Landed" }
        if now >= departure { return "In Flight" }
        if departure.timeIntervalSince(now) < 35 * 60 { return "Boarding" }
        return delayed ? "Delayed" : "Scheduled"
    }

    func finished(_ now: Date) -> Bool { ["Landed", "Cancelled", "Diverted"].contains(phase(now)) }
    func progress(_ now: Date) -> Double {
        if phase(now) == "Landed" { return 1 }
        return max(0, min(1, now.timeIntervalSince(departure) / max(1, arrival.timeIntervalSince(departure))))
    }
    func clock(_ departing: Bool) -> String {
        let format = DateFormatter()
        format.timeZone = TimeZone(identifier: departing ? originZone : destinationZone) ?? .gmt
        format.locale = Locale(identifier: "en_US_POSIX")
        format.dateFormat = "HH:mm"
        return format.string(from: departing ? departure : arrival)
    }

    func timeline(after now: Date) -> [Date] {
        var entries = [now, departure.addingTimeInterval(-2100 + 1), departure, arrival, arrival.addingTimeInterval(900)]
        if let staleDate { entries.append(staleDate) }
        let interval = arrival.timeIntervalSince(departure)
        for step in 1..<24 { entries.append(departure.addingTimeInterval(interval * Double(step) / 24)) }
        return Set(entries.filter { $0 >= now }).sorted()
    }

    enum Demo: String, CaseIterable, Identifiable {
        case before = "Before departure", gate = "Gate change", flight = "In flight", stale = "Old report", landed = "Arrived"
        var id: String { rawValue }
    }

    static func demoTime(_ stage: Demo, flyingAt start: Date) -> Date {
        switch stage {
        case .before: start.addingTimeInterval(-7200)
        case .gate: start.addingTimeInterval(-1500)
        case .flight: start.addingTimeInterval(2340)
        case .stale: start.addingTimeInterval(3780)
        case .landed: start.addingTimeInterval(6080)
        }
    }

    static func example(_ stage: Demo, at now: Date, id: UUID = UUID()) -> Self {
        let start = now.addingTimeInterval(now.timeIntervalSince(demoTime(stage, flyingAt: now)))
        return FlightGlance(id: id, number: "DL 1533", from: "MSP", to: "ORD",
                            fromName: "Minneapolis–Saint Paul International Airport",
                            toName: "Chicago O’Hare International Airport",
                            originZone: "America/Chicago", destinationZone: "America/Chicago",
                            gate: stage == .before ? "F3" : "F12",
                            departure: start, arrival: start.addingTimeInterval(5940),
                            report: stage == .stale ? now.addingTimeInterval(-2700) : now,
                            delayed: false, sample: true)
    }

    struct Storage: Sendable {
        let folder: URL
        var file: URL { folder.appendingPathComponent("TrackedFlight.json") }

        #if os(iOS)
        static var shared: Self? {
            FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: FlightGlance.group)
                .map { Self(folder: $0) }
        }
        #endif

        func load() -> FlightGlance? {
            guard let data = try? Data(contentsOf: file) else { return nil }
            return try? JSONDecoder().decode(FlightGlance.self, from: data)
        }

        func write(_ item: FlightGlance?) throws {
            guard let item else {
                if FileManager.default.fileExists(atPath: file.path) { try FileManager.default.removeItem(at: file) }
                return
            }
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            let data = try JSONEncoder().encode(item)
            #if os(iOS)
            try data.write(to: file, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
            #else
            try data.write(to: file, options: .atomic)
            #endif
        }
    }
}

#if canImport(ActivityKit)
import ActivityKit

struct FlightAttributes: ActivityAttributes {
    typealias ContentState = FlightGlance
    let id: UUID
}
#endif

#if canImport(SwiftUI)
import SwiftUI

struct FlightGlanceCard: View {
    let item: FlightGlance
    let date: Date
    var live = false
    var compact = false
    private let sky = Color(red: 0.27, green: 0.75, blue: 1)

    var body: some View {
        VStack(alignment: .leading, spacing: compact ? 7 : 11) {
            HStack(spacing: 7) {
                Image(systemName: "airplane.circle.fill").foregroundStyle(sky)
                Text(item.number).lineLimit(1).minimumScaleFactor(0.65)
                if item.sample && !compact { Text("SAMPLE").font(.caption2.bold()).foregroundStyle(.secondary) }
                Spacer(minLength: 2)
                if !item.gate.isEmpty {
                    Text(item.gate).font(.system(size: 14, weight: .bold, design: .rounded))
                        .lineLimit(1).minimumScaleFactor(0.6)
                        .padding(.horizontal, 7).padding(.vertical, 3)
                        .foregroundStyle(Color.black).background(Color.yellow, in: RoundedRectangle(cornerRadius: 6))
                        .accessibilityIdentifier("surface.gate")
                }
            }.font(.subheadline.weight(.semibold))
            HStack(spacing: 6) {
                station(item.from, name: item.fromName, leaving: true)
                Spacer(minLength: 0)
                Image(systemName: "airplane").font(.subheadline).foregroundStyle(sky)
                Spacer(minLength: 0)
                station(item.to, name: item.toName, leaving: false)
            }
            if live && date >= item.departure && date < item.arrival && !item.finished(date) {
                ProgressView(timerInterval: item.departure...item.arrival, countsDown: false) { EmptyView() } currentValueLabel: { EmptyView() }
                    .tint(sky)
            } else {
                ProgressView(value: item.progress(date)).tint(sky)
            }
            HStack(spacing: 6) {
                Text(item.phase(date)).foregroundStyle(sky).accessibilityIdentifier("surface.phase")
                Spacer(minLength: 0)
                if item.stale(date) {
                    Text("Stale").foregroundStyle(.orange).accessibilityIdentifier("surface.stale")
                } else if !compact {
                    Text(item.report == nil ? "Schedule estimate" : "Last update " + Self.local(item.report ?? date))
                        .foregroundStyle(.secondary)
                } else if item.sample { Text("Sample").foregroundStyle(.secondary) }
            }.font(.caption.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.7)
        }
        .foregroundStyle(Color.white)
        .environment(\.colorScheme, .dark)
    }

    private func station(_ code: String, name: String, leaving: Bool) -> some View {
        VStack(alignment: leaving ? .leading : .trailing, spacing: 3) {
            Text(code).font(.system(size: compact ? 19 : 25, weight: .bold, design: .rounded))
            if !compact {
                Text(name).font(.caption2).lineLimit(1).truncationMode(.tail).foregroundStyle(.secondary)
            }
            Text(item.clock(leaving)).font(.system(size: compact ? 13 : 18, weight: .semibold, design: .rounded))
                .monospacedDigit()
        }.fixedSize(horizontal: false, vertical: true)
    }

    private static func local(_ stamp: Date) -> String {
        stamp.formatted(date: .omitted, time: .shortened)
    }
}
#endif
