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
                            let title = label == PassportArchive.all ? (dark ? "ALL-TIME" : "All-Time") : label
                            Text(title).font(.footnote.weight(selected ? .semibold : .medium)).monospacedDigit()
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
}

struct PassportReports: View {
    @EnvironmentObject private var library: FlightLibrary
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize
    @Binding var period: String
    let archive: PassportArchive
    let navigate: (PassportDestination) -> Void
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
            overviewHeader(stats)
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
            .safeAreaInset(edge: .bottom, spacing: 0) {
                PassportDestinations(select: navigate)
            }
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

    private func overviewHeader(_ stats: TripSummary) -> some View {
        let summary = stats.passportSummary(period: period) { library.preferences.distance($0) }
        return HStack(spacing: 6) {
            Button { dismiss() } label: {
                HStack(spacing: 8) {
                    Text("Passport").font(.largeTitle.bold()).lineLimit(1).minimumScaleFactor(0.65)
                    Image(systemName: "chevron.down").font(.subheadline.weight(.bold))
                }.frame(minHeight: 44).contentShape(Rectangle())
            }
            .accessibilityLabel("Close reports").accessibilityHint("Return to the Passport cover")
            .accessibilityIdentifier("reports.close")
            Spacer(minLength: 1)
            ShareLink(item: summary) {
                Image(systemName: "square.and.arrow.up").font(.title3.weight(.medium))
                    .frame(width: 44, height: 44).contentShape(Rectangle())
            }
            .accessibilityLabel("Share Passport totals").accessibilityIdentifier("reports.share.overview")
            Button { navigate(.profile) } label: {
                ProfileBadge(name: library.preferences.shortName)
                    .frame(width: 44, height: 44).contentShape(Rectangle())
            }
            .accessibilityLabel("Profile and settings").accessibilityIdentifier("reports.go.profile")
        }
        .padding(.horizontal, 16).padding(.top, 8)
    }

    private func share(_ caption: String, id: String, text: String, sample: Bool) -> some View {
        let note = sample ? "\nIncludes sample flights." : ""
        return ShareLink(item: "Flighty Passport · \(period)\n\(text)\(note)") {
            Image(systemName: "square.and.arrow.up").font(.body.weight(.medium))
                .frame(width: 44, height: 44).contentShape(Rectangle())
        }
        .accessibilityLabel("Share \(caption)")
        .accessibilityIdentifier("reports.share." + id)
    }

    private func heading(_ caption: String, text: String, sample: Bool, cover: Bool = false) -> some View {
        HStack(alignment: .top, spacing: 4) {
            VStack(alignment: .leading, spacing: 4) {
                Text(caption).font(cover ? .headline.weight(.medium) : .headline)
                    .tracking(cover ? 0.45 : 0).minimumScaleFactor(0.72)
                if cover {
                    Label("PASSPORT · PASS · PASAPORTE", systemImage: "person.text.rectangle")
                        .font(.caption2.weight(.medium)).opacity(0.79).accessibilityHidden(true)
                }
            }
            Spacer(minLength: 1)
            share(caption, id: cover ? "flights" : "aircraft", text: text, sample: sample)
                .padding(.trailing, -8).padding(.top, -8)
        }
    }

    private func field(_ name: String, _ value: String, small: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(name).font(.caption.weight(.medium)).foregroundStyle(.white.opacity(0.8))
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
            .padding(.horizontal, 12).frame(minHeight: 44)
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
                    text: "\(count) flights · \(distance) · \(duration(stats.minutes))", sample: sample, cover: true)
            let summaryColumns: [GridItem] = typeSize.isAccessibilitySize
                ? [GridItem(.flexible(), alignment: .leading)]
                : [GridItem(.flexible(minimum: 88, maximum: 104), spacing: 12, alignment: .leading),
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
        let loss = report.arrivalLoss
        return VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .top, spacing: 4) {
                VStack(alignment: .leading, spacing: 1) {
                    Text(loss.amount)
                        .font(.system(size: 60, weight: .bold)).monospacedDigit()
                        .lineLimit(1).minimumScaleFactor(0.48)
                    Text(loss.description).font(.headline)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Arrival delays")
                .accessibilityValue("\(late) lost, \(early) gained")
                .accessibilityIdentifier("reports.arrival-loss")
                Spacer(minLength: 2)
                share("Arrival delays", id: "delays",
                      text: "\(late) lost to late arrivals · \(early) gained on early arrivals", sample: sample)
                    .padding(.trailing, -8).padding(.top, -6)
            }
            if report.late.isEmpty {
                Text("No late arrivals recorded").font(.subheadline).opacity(0.85)
            } else {
                let average = Int((Double(report.lateMinutes) / Double(report.late.count)).rounded())
                Text("Delayed flights averaged \(duration(average)) late").font(.subheadline).opacity(0.85)
            }
            link("All Delay Stats", id: "delays") { destination = .delays }
                .padding(.top, 5)
        }
        .padding(15).foregroundStyle(.white)
        .background(LinearGradient(colors: [Color(red: 0.63, green: 0.05, blue: 0.07),
                                            Color(red: 0.32, green: 0.01, blue: 0.04),
                                            Color(red: 0.51, green: 0.15, blue: 0.10)],
                                   startPoint: .topLeading, endPoint: .bottomTrailing), in: .rect(cornerRadius: 16))
    }

    private func aircraftCard(_ report: PassportMetrics) -> some View {
        let first = report.ranked(.aircraft).first
        let sample = report.trips.contains(where: { $0.source == .example })
        return VStack(alignment: .leading, spacing: 3) {
            if let first {
                heading("Most flown aircraft", text: "\(first.id) · \(first.flights) flights", sample: sample)
                Text(first.id).font(.largeTitle).lineLimit(1).minimumScaleFactor(0.62)
                    .accessibilityIdentifier("reports.aircraft-name")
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
