import SwiftUI

struct ArrivalHistoryPanel: View {
    @EnvironmentObject private var library: FlightLibrary
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var scope = ArrivalHistory.Scope.flight
    @State private var selected: ArrivalHistory.Band?
    let trip: Trip

    private var title: String {
        switch scope {
        case .flight: "\(trip.flight) · \(trip.compact)"
        case .destination: "Arrivals at \(trip.destination)"
        case .all: "All destinations"
        }
    }

    var body: some View {
        let history = ArrivalHistory(trip: trip, saved: library.archive.trips, now: library.now, scope: scope)
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    scopeSelector
                    VStack(alignment: .leading, spacing: 14) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(title).font(.title3.bold()).accessibilityIdentifier("history.title")
                            Text(trip.source == .example ? "Sample flights only · Last 60 days" : "My flights · Last 60 days")
                                .font(.subheadline.weight(.medium)).foregroundStyle(.secondary)
                                .accessibilityIdentifier("history.source")
                        }
                        if history.count == 0 {
                            Divider()
                            Label("No matching outcomes", systemImage: "tray")
                                .font(.headline).accessibilityIdentifier("history.empty")
                            Text(scope == .all
                                 ? "Completed trips need a saved arrival status to appear here."
                                 : "Choose a wider group above to compare other saved flights.")
                                .foregroundStyle(.secondary).font(.subheadline)
                        } else {
                            summary(history)
                            VStack(spacing: 0) {
                                ForEach(ArrivalHistory.Band.allCases, id: \.self) { band in
                                    distribution(band, in: history)
                                }
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(16)
                    .background(Color.surface, in: RoundedRectangle(cornerRadius: 18))
                    explanation(history)
                }.padding(16)
            }
            .background(Color.flightBackground.ignoresSafeArea())
            .navigationTitle("Arrival History")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }.accessibilityIdentifier("history.close")
                }
            }
            .navigationDestination(item: $selected) { band in
                ArrivalHistoryRecords(band: band, title: title, trips: history.records(in: band))
            }
        }
    }

    private var scopeSelector: some View {
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout()) : AnyLayout(HStackLayout(spacing: 4))
        return layout {
            ForEach(ArrivalHistory.Scope.allCases, id: \.self) { option in
                Button {
                    scope = option
                } label: {
                    Text(option == .flight ? "Flight" : (option == .destination ? trip.destination : "All"))
                        .font(.subheadline.weight(.semibold))
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background(scope == option ? Color.surface : Color.clear, in: .rect(cornerRadius: 11))
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(scopeDescription(option))
                .accessibilityAddTraits(option == scope ? .isSelected : [])
                .accessibilityIdentifier("history.scope." + option.rawValue)
            }
        }
        .padding(4)
        .background(Color.secondary.opacity(0.13), in: .rect(cornerRadius: 15))
    }

    private func scopeDescription(_ option: ArrivalHistory.Scope) -> String {
        switch option {
        case .flight: "Same flight number and route"
        case .destination: "Arrivals at " + trip.destination
        case .all: "All destinations"
        }
    }

    private func summary(_ history: ArrivalHistory) -> some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12))
            : AnyLayout(HStackLayout(alignment: .bottom, spacing: 8))
        return layout {
            metric("Late", value: history.percent(history.lateCount), symbol: "clock", id: "late")
            metric("Avg. late", value: history.averageLateMinutes.map(duration) ?? "—",
                   symbol: "stopwatch", id: "average")
            metric("Flights", value: String(history.count), symbol: "airplane", id: "count")
        }
    }

    private func metric(_ label: String, value: String, symbol: String, id: String) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(label).font(.caption.weight(.medium)).foregroundStyle(.secondary)
            HStack(spacing: 5) {
                Image(systemName: symbol).font(.subheadline)
                Text(value).font(.headline.monospacedDigit())
                    .accessibilityIdentifier("history.metric." + id)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func tint(_ band: ArrivalHistory.Band) -> Color {
        switch band {
        case .early: .flightGreen
        case .within14: .green
        case .delay15: .runway
        case .delay30: .orange
        case .delay45: .red
        case .cancelled: .pink
        case .diverted: .purple
        }
    }

    private func distribution(_ band: ArrivalHistory.Band, in history: ArrivalHistory) -> some View {
        let count = history.records(in: band).count
        let percent = history.percent(count)
        let vertical = typeSize.isAccessibilitySize
        let layout = vertical ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4)) : AnyLayout(HStackLayout(spacing: 8))
        return Button {
            selected = band
        } label: {
            layout {
                Text(band.title)
                    .frame(width: vertical ? nil : 94, alignment: .leading)
                GeometryReader { proxy in
                    ZStack(alignment: .leading) {
                        Rectangle().fill(Color.secondary.opacity(0.15))
                        Rectangle().fill(tint(band)).frame(width: proxy.size.width * CGFloat(history.fraction(band)))
                    }.clipShape(.rect(cornerRadius: 5))
                }.frame(height: 16)
                HStack(spacing: 4) {
                    Text(percent).monospacedDigit()
                    Image(systemName: "chevron.right").font(.caption2.weight(.semibold))
                        .foregroundStyle(.secondary).opacity(count == 0 ? 0 : 1)
                }.frame(width: vertical ? nil : 64, alignment: .trailing)
            }
            .font(.subheadline.weight(.medium))
            .frame(minHeight: 44)
            .padding(.vertical, vertical ? 8 : 0)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(count == 0)
        .accessibilityLabel("\(band.title), \(count) of \(history.count), \(percent)")
        .accessibilityIdentifier("history.band." + band.rawValue)
    }

    private func explanation(_ history: ArrivalHistory) -> some View {
        let first = trip.to.time(history.start, pattern: "MMM d, yyyy")
        let last = trip.to.time(history.end, pattern: "MMM d, yyyy")
        return VStack(alignment: .leading, spacing: 8) {
            Label("\(first) – \(last) · \(trip.destination) time", systemImage: "calendar")
                .fontWeight(.medium)
            Text("Based on scheduled arrival. Excludes this flight and friends’ trips. A cancellation or diversion counts once, with no arrival time.")
            if history.omitted > 0 {
                Text("\(history.omitted) excluded for missing or incomplete arrival records.")
                    .accessibilityIdentifier("history.omitted")
            }
            Text("Late means 15 minutes or more after schedule. The average covers only late flights. Zero minutes means no recorded change.")
            if trip.source != .example {
                Text("Only saved outcomes appear here. Provider times may include estimates. Sample flights stay separate.")
            }
        }.font(.footnote).foregroundStyle(.secondary)
    }
}

private struct ArrivalHistoryRecords: View {
    let band: ArrivalHistory.Band
    let title: String
    let trips: [Trip]
    @State private var timeline: Trip?
    @EnvironmentObject private var library: FlightLibrary

    var body: some View {
        List {
            Section {
                ForEach(trips) { trip in
                    Button { timeline = trip } label: {
                        VStack(alignment: .leading, spacing: 7) {
                            Text("\(trip.flight) · \(trip.compact)").font(.headline)
                            Text(trip.to.time(trip.arrival, pattern: "EEE, MMM d, yyyy · z"))
                                .font(.subheadline).foregroundStyle(.secondary)
                            if band != .cancelled && band != .diverted {
                                Text(times(trip)).font(.subheadline.monospacedDigit())
                            }
                            Label("Flight timeline", systemImage: "list.bullet.below.rectangle")
                                .font(.subheadline.weight(.medium)).foregroundStyle(Color.flightBlue)
                        }.padding(.vertical, 4).frame(maxWidth: .infinity, alignment: .leading)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(recordLabel(trip))
                    .accessibilityIdentifier("history.trip." + trip.flight.filter { !$0.isWhitespace })
                }
            } header: {
                Text(title)
            } footer: {
                Text(trips.first?.source == .example ? "Sample flights · destination local times" : "My flights · destination local times")
            }
        }
        .navigationTitle(band.title)
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $timeline) { Chronology(trip: $0) }
    }

    private func recordLabel(_ trip: Trip) -> String {
        let date = trip.to.time(trip.arrival, pattern: "EEE, MMM d, yyyy")
        let review = band == .cancelled || band == .diverted ? band.title : times(trip)
        return "\(trip.flight), \(trip.compact), \(date), \(review), Flight timeline"
    }

    private func times(_ trip: Trip) -> String {
        let planned = library.preferences.clock(trip.arrival, at: trip.to)
        if trip.arrivalDelay == 0 { return planned + " · No time change" }
        let revised = library.preferences.clock(trip.touchdown, at: trip.to)
        let delta = trip.arrivalDelay > 0 ? "+\(trip.arrivalDelay)" : "\(trip.arrivalDelay)"
        return "\(planned) → \(revised) · \(delta) min"
    }
}
