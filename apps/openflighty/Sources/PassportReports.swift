import SwiftUI

struct PassportPeriodStrip: View {
    let periods: [String]
    @Binding var selection: String
    let prefix: String
    let dark: Bool
    @Environment(\.accessibilityReduceMotion) private var reducedMotion

    var body: some View {
        ScrollViewReader { scroll in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 4) {
                    ForEach(periods, id: \.self) { label in
                        let selected = label == selection
                        let ink = dark ? Color.white : Color.primary
                        Button {
                            withAnimation(reducedMotion ? nil : .snappy) {
                                selection = label
                                scroll.scrollTo(label, anchor: .center)
                            }
                        } label: {
                            Text(label).font(.footnote.bold()).monospacedDigit()
                                .padding(.horizontal, 11).frame(minHeight: 40)
                                .foregroundStyle(ink.opacity(selected ? 1 : 0.63))
                                .background(ink.opacity(selected ? 0.115 : 0), in: .rect(cornerRadius: 12))
                        }
                        .id(label).buttonStyle(.plain)
                        .accessibilityIdentifier(prefix + label)
                        .accessibilityAddTraits(selected ? .isSelected : [])
                    }
                }
                .padding(.horizontal, 14)
            }
            .onAppear { scroll.scrollTo(selection, anchor: .center) }
            .onChange(of: selection) { _, value in scroll.scrollTo(value, anchor: .center) }
        }
    }
}

/// Approximate scale comparisons using NASA's Earth equatorial diameter and
/// the mean Earth-Moon separation, in miles. See science.nasa.gov/earth/facts
/// and science.nasa.gov/moon/facts.
extension TripSummary {
    var equators: Double { Double(miles) / (7_926 * Double.pi) }
    var lunarDistance: Double { Double(miles) / 238_855 }
    var compactDuration: String {
        minutes < 1440 ? duration(minutes) : "\(minutes / 1440)d \((minutes % 1440) / 60)h"
    }
}

struct PassportReports: View {
    @EnvironmentObject private var library: FlightLibrary
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize
    @Binding var period: String
    let archive: PassportArchive
    @State private var destination: Report?
    @State private var showingAircraft = false
    private enum Report: String, Identifiable {
        case flights, delays
        var id: Self { self }
    }

    var body: some View {
        let stats = TripSummary(trips: archive.trips(in: period))
        let report = PassportMetrics(trips: stats.trips)
        VStack(spacing: 8) {
            HStack {
                Text("Passport").font(.largeTitle.bold()).lineLimit(1).minimumScaleFactor(0.65)
                Spacer()
                Button { dismiss() } label: {
                    Image(systemName: "xmark").font(.headline).frame(width: 42, height: 42)
                        .background(.secondary.opacity(0.1), in: Circle())
                }
                .accessibilityLabel("Close reports").accessibilityIdentifier("reports.close")
            }
            .padding(.horizontal, 18).padding(.top, 18)
            PassportPeriodStrip(periods: archive.periods, selection: $period, prefix: "reports.period.", dark: false)
            ScrollView {
                VStack(spacing: 10) {
                    flightsCard(stats, report: report)
                    delaysCard(report)
                    aircraftCard(report)
                    if stats.trips.contains(where: { $0.source == .example }) {
                        Text("Includes sample flights").font(.footnote).foregroundStyle(.secondary)
                            .padding(.vertical, 12)
                    }
                }
                .padding(.horizontal, 15).padding(.vertical, 6)
            }
            .scrollIndicators(.hidden)
        }
        .background(Color(uiColor: .systemBackground))
        .foregroundStyle(.primary)
        .buttonStyle(.plain)
        .preferredColorScheme(library.preferences.colorScheme ?? .light)
        .sheet(item: $destination) { page in
            switch page {
            case .flights: TravelGraphs(stats: stats)
            case .delays: ArrivalReport(report: report, period: period)
            }
        }
        .fullScreenCover(isPresented: $showingAircraft) {
            AircraftReport(archive: archive, period: $period)
        }
    }

    private func heading(_ caption: String, text: String, sample: Bool) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(caption).font(.headline).minimumScaleFactor(0.72)
            Spacer(minLength: 3)
            let note = sample ? "\nIncludes sample flights." : ""
            ShareLink(item: "Flighty Passport · \(period)\n\(text)\(note)") {
                Image(systemName: "square.and.arrow.up")
                    .font(.body.weight(.medium)).frame(width: 36, height: 36)
            }.accessibilityLabel("Share \(caption)")
        }
    }

    private func field(_ name: String, _ value: String, small: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(name).font(.caption.weight(.medium)).foregroundStyle(.white.opacity(0.72))
            Text(value).font(small ? .title2.bold() : .largeTitle.bold()).monospacedDigit()
                .lineLimit(1).minimumScaleFactor(0.52)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private func link(_ title: String, id: String, open: @escaping () -> Void) -> some View {
        Button(action: open) {
            HStack {
                Text(title).font(.body.weight(.medium))
                Spacer()
                Image(systemName: "chevron.right").font(.subheadline.bold()).opacity(0.7)
            }
            .padding(.horizontal, 12).frame(minHeight: 42)
            .background(.white.opacity(0.16), in: .rect(cornerRadius: 11))
        }.accessibilityIdentifier("reports." + id)
    }

    private func flightsCard(_ stats: TripSummary, report: PassportMetrics) -> some View {
        let count = stats.trips.count
        let distance = library.preferences.distance(stats.miles)
        let sample = stats.trips.contains(where: { $0.source == .example })
        let title = period == PassportArchive.all ? "ALL-TIME" : period
        return VStack(alignment: .leading, spacing: 11) {
            heading(title + " FLIGHTY PASSPORT",
                    text: "\(count) flights · \(distance) · \(duration(stats.minutes))", sample: sample)
            let summaryColumns: [GridItem] = typeSize.isAccessibilitySize
                ? [GridItem(.flexible(), alignment: .leading)]
                : [GridItem(.flexible(minimum: 88, maximum: 120), spacing: 12, alignment: .leading),
                   GridItem(.flexible(minimum: 110), alignment: .leading)]
            LazyVGrid(columns: summaryColumns, alignment: .leading, spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    field("FLIGHTS", "\(count)").accessibilityIdentifier("reports.flight-count")
                    Text("\(report.international) international")
                        .font(.caption).lineLimit(1).minimumScaleFactor(0.72).opacity(0.68)
                }
                VStack(alignment: .leading, spacing: 2) {
                    field("DISTANCE", distance).accessibilityIdentifier("reports.flight-distance")
                    let turns = stats.equators.formatted(.number.precision(.fractionLength(1)))
                    Text("\(turns)× around the world")
                        .font(.caption).lineLimit(1).minimumScaleFactor(0.68).opacity(0.68)
                }
            }
            let columns = typeSize.isAccessibilitySize ? 1 : 3
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), alignment: .leading), count: columns), spacing: 8) {
                field("FLIGHT TIME", stats.compactDuration, small: true)
                field("AIRPORTS", "\(stats.airports.count)", small: true)
                field("AIRLINES", "\(stats.carriers)", small: true)
            }
            link("All Flight Stats", id: "flights") { destination = .flights }
        }
        .padding(15).foregroundStyle(.white)
        .background(LinearGradient(colors: [Color(red: 0.10, green: 0.01, blue: 0.28),
                                            Color(red: 0.09, green: 0.07, blue: 0.32),
                                            Color(red: 0.15, green: 0.26, blue: 0.56)],
                                   startPoint: .top, endPoint: .bottom), in: .rect(cornerRadius: 18))
    }

    private func delaysCard(_ report: PassportMetrics) -> some View {
        let late = duration(report.lateMinutes)
        let early = duration(report.earlyMinutes)
        let sample = report.trips.contains(where: { $0.source == .example })
        return VStack(alignment: .leading, spacing: 8) {
            heading("Arrival delays", text: "\(late) lost to late arrivals · \(early) gained on early arrivals", sample: sample)
            Text(late).font(.system(size: 49, weight: .bold, design: .rounded)).monospacedDigit()
            Text("lost to late arrivals").font(.headline)
            if report.late.isEmpty {
                Text("No late arrivals recorded").font(.subheadline).opacity(0.78)
            } else {
                let average = Int((Double(report.lateMinutes) / Double(report.late.count)).rounded())
                Text("Delayed flights averaged \(duration(average)) late").font(.subheadline).opacity(0.78)
            }
            link("All Delay Stats", id: "delays") { destination = .delays }
        }
        .padding(15).foregroundStyle(.white)
        .background(LinearGradient(colors: [Color(red: 0.33, green: 0.01, blue: 0.04),
                                            Color(red: 0.56, green: 0.12, blue: 0.09)],
                                   startPoint: .topTrailing, endPoint: .bottomLeading), in: .rect(cornerRadius: 18))
    }

    private func aircraftCard(_ report: PassportMetrics) -> some View {
        let first = report.ranked(.aircraft).first
        let sample = report.trips.contains(where: { $0.source == .example })
        return VStack(alignment: .leading, spacing: 3) {
            if let first {
                heading("Most flown aircraft", text: "\(first.id) · \(first.flights) flights", sample: sample)
                Text(first.id).font(.largeTitle).lineLimit(1).minimumScaleFactor(0.62)
                Text("\(first.flights) flights · \(duration(first.minutes))")
                    .font(.subheadline).opacity(0.78)
                AirframeIllustration(type: first.id).shadow(color: .black.opacity(0.14), radius: 5, y: 5)
            } else {
                Text("Aircraft").font(.title2.bold())
                Text("No aircraft types recorded").font(.subheadline).padding(.bottom, 10)
            }
            link("All Aircraft Stats", id: "aircraft") { showingAircraft = true }
        }
        .padding(15).foregroundStyle(Color(red: 0.03, green: 0.10, blue: 0.24))
        .background(LinearGradient(colors: [Color(red: 0.77, green: 0.89, blue: 1),
                                            Color(red: 0.83, green: 0.83, blue: 0.98),
                                            Color(red: 0.57, green: 0.77, blue: 0.96)],
                                   startPoint: .topLeading, endPoint: .bottomTrailing), in: .rect(cornerRadius: 18))
    }
}
