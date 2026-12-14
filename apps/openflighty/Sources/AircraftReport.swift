import SwiftUI

struct AircraftReport: View {
    let archive: PassportArchive
    @Binding var period: String

    var body: some View {
        let report = PassportMetrics(trips: archive.trips(in: period))
        AircraftResults(report: report, periods: archive.periods, period: $period)
    }
}

private struct AircraftResults: View {
    @EnvironmentObject private var library: FlightLibrary
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var type
    let report: PassportMetrics
    let periods: [String]
    @Binding var period: String
    @State private var metric = PassportMetrics.Metric.flights

    private let skyInk = Color(red: 0.025, green: 0.18, blue: 0.31)
    private var summary: String {
        report.aircraftSummary(period: period, by: metric) { library.preferences.distance($0) }
    }

    var body: some View {
        let aircraft = report.ranked(.aircraft)
        let tails = report.registrations
        VStack(spacing: 0) {
            header
            GeometryReader { viewport in
                ScrollViewReader { reader in
                    ScrollView {
                        VStack(spacing: 0) {
                            sky(aircraft, tails: tails, reader: reader, available: viewport.size.height)
                            VStack(alignment: .leading, spacing: 20) {
                                if !aircraft.isEmpty {
                                    types(aircraft).id("types")
                                    Divider()
                                }
                                cabinAndSeat
                                if !tails.isEmpty { registrations(tails) }
                                Text("Rankings use recorded details only. Seat numbers are shown as entered.")
                                    .font(.footnote).foregroundStyle(.secondary)
                            }
                            .padding(.horizontal, 16).padding(.top, 16).padding(.bottom, 32)
                        }
                    }
                    .id(period)
                }
            }
        }
    }

    private var header: some View {
        VStack(spacing: 8) {
            HStack {
                Button { dismiss() } label: {
                    Image(systemName: "xmark").font(.system(size: 20)).frame(width: 44, height: 44)
                }
                .accessibilityLabel("Close aircraft statistics").accessibilityIdentifier("aircraft.close")
                Spacer()
                Text("Aircraft Stats").font(.headline).accessibilityAddTraits(.isHeader)
                Spacer()
                ShareLink(item: summary) {
                    Image(systemName: "square.and.arrow.up").font(.system(size: 21)).frame(width: 44, height: 44)
                }
                .accessibilityLabel("Share aircraft rankings").accessibilityIdentifier("aircraft.share")
            }
            .foregroundStyle(.black).padding(.horizontal, 6)
            PassportPeriodStrip(periods: periods, selection: $period, prefix: "aircraft.period.", dark: false)
                .environment(\.colorScheme, .light)
        }
        .buttonStyle(.plain).padding(.bottom, 9)
        .background {
            LinearGradient(colors: [Color(red: 0.83, green: 0.94, blue: 1.00),
                                    Color(red: 0.75, green: 0.80, blue: 1.00)],
                           startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea(edges: .top)
        }
    }

    private func count(_ number: Int) -> String { number == 1 ? "1 flight" : "\(number) flights" }

    private func sky(_ planes: [PassportMetrics.Totals], tails: [PassportMetrics.Registration],
                     reader: ScrollViewProxy, available: CGFloat) -> some View {
        let times = report.aircraftTimes
        let logged = planes.reduce(0) { $0 + $1.flights }
        let layout = type.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12))
            : AnyLayout(HStackLayout(alignment: .top, spacing: 11))
        return VStack(alignment: .leading, spacing: 14) {
            layout {
                fact("Aircraft types", "\(planes.count)", badge: count(logged))
                    .accessibilityIdentifier("aircraft.recorded")
                if let first = times.first, let last = times.last {
                    fact("Shortest flight", duration(first.minutes), badge: first.model)
                        .accessibilityIdentifier("aircraft.shortest")
                    fact("Longest flight", duration(last.minutes), badge: last.model)
                        .accessibilityIdentifier("aircraft.longest")
                }
            }
            if let leader = planes.first {
                Spacer(minLength: 3)
                VStack(alignment: .leading, spacing: 5) {
                    Text("Most flown aircraft").font(.subheadline.weight(.semibold))
                    Text(leader.id).font(.system(size: 36, weight: .medium)).lineLimit(1).minimumScaleFactor(0.53)
                        .accessibilityIdentifier("aircraft.leader")
                    Text(count(leader.flights) + " · " + duration(leader.minutes))
                        .font(.subheadline).foregroundStyle(skyInk.opacity(0.88))
                }
                AirframeIllustration(type: leader.id)
                    .shadow(color: .black.opacity(0.21), radius: 6, y: 5)
                    .padding(.horizontal, -6).padding(.top, -11)
                ForEach(Array(planes.dropFirst().prefix(2).enumerated()), id: \.element.id) { index, item in
                    HStack(spacing: 8) {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(item.id).font(.subheadline.weight(.semibold)).lineLimit(2).minimumScaleFactor(0.75)
                            Text(count(item.flights)).font(.footnote).opacity(0.90)
                        }
                        .foregroundStyle(.white).shadow(color: .black.opacity(0.24), radius: 2)
                        .frame(width: type.isAccessibilitySize ? 148 : 110, alignment: .leading)
                        Color.clear
                            .frame(maxWidth: .infinity).frame(height: 63)
                            .overlay(alignment: .leading) {
                                AirframeIllustration(type: item.id)
                                    .frame(width: 310)
                                    .shadow(color: .black.opacity(0.17), radius: 4, y: 3)
                            }
                    }
                    .padding(.leading, index == 1 && !type.isAccessibilitySize ? 42 : 0)
                }
            } else {
                Text("No aircraft types recorded").font(.headline)
                    .padding(.vertical, 26)
            }
            if let frequent = tails.first {
                Divider().overlay(.white.opacity(0.20))
                featuredRegistration(frequent)
            }
            if !planes.isEmpty {
                Spacer(minLength: 0)
                Button { reader.scrollTo("types", anchor: .top) } label: {
                    HStack {
                        Spacer()
                        Image(systemName: "chevron.down").font(.system(size: 23, weight: .bold))
                        Spacer()
                    }
                    .frame(minHeight: 44).foregroundStyle(.white.opacity(0.8))
                    .overlay(alignment: .trailing) {
                        Image(systemName: "airplane").font(.system(size: 17)).rotationEffect(.degrees(-45))
                            .frame(width: 34, height: 34)
                            .overlay(RoundedRectangle(cornerRadius: 9).stroke(.white, lineWidth: 1))
                            .foregroundStyle(.white)
                    }
                    .contentShape(Rectangle())
                }
                .accessibilityLabel("Aircraft types").accessibilityIdentifier("aircraft.types")
            }
        }
        .padding(.horizontal, 16).padding(.vertical, 12)
        .frame(maxWidth: .infinity, minHeight: planes.count >= 3 ? available : 0, alignment: .topLeading)
        .foregroundStyle(skyInk).buttonStyle(.plain)
        .background(AircraftBackdrop())
        .clipped()
    }

    private func fact(_ name: String, _ value: String, badge: String) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            Text(name).font(.subheadline.weight(.semibold)).lineLimit(2).minimumScaleFactor(0.76)
            Text(value).font(.title2.weight(.medium)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.66)
            Text(badge).font(.system(size: 12, weight: .medium, design: .monospaced))
                .lineLimit(1).minimumScaleFactor(0.65).padding(.vertical, 4).padding(.horizontal, 7)
                .background(.white.opacity(0.43), in: .rect(cornerRadius: 7))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(name + ", " + value)
        .accessibilityValue(badge)
    }

    private func featuredRegistration(_ tail: PassportMetrics.Registration) -> some View {
        HStack(spacing: 8) {
            RegistrationProfile(registration: tail.id, ink: .white.opacity(0.66))
                .padding(.leading, -28)
            VStack(alignment: .leading, spacing: 4) {
                Text(tail.flights == 1 ? "Recorded tail number" : "Most frequent tail")
                    .font(.subheadline.weight(.semibold))
                Text(count(tail.flights)).font(.title).monospacedDigit()
                Text(tail.id).font(.headline).lineLimit(1).minimumScaleFactor(0.66)
                if !tail.caption.isEmpty {
                    Text(tail.caption).font(.caption).opacity(0.86).lineLimit(2)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .foregroundStyle(.white)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("aircraft.featuredTail")
    }

    private func types(_ planes: [PassportMetrics.Totals]) -> some View {
        let rows = report.ranked(.aircraft, by: metric)
        let peak = max(1, rows.first?.value(for: metric) ?? 1)
        let logged = planes.reduce(0) { $0 + $1.flights }
        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Aircraft Types").font(.title3.weight(.semibold))
                Spacer()
                ShareLink(item: summary) {
                    Label("Share", systemImage: "square.and.arrow.up")
                        .font(.subheadline.weight(.medium)).padding(.horizontal, 10)
                        .frame(minHeight: 34)
                        .overlay(RoundedRectangle(cornerRadius: 9).stroke(Color.secondary.opacity(0.32)))
                }
                .foregroundStyle(.primary)
                .accessibilityLabel("Share ranked aircraft types")
                .accessibilityIdentifier("aircraft.shareTypes")
            }
            HStack(alignment: .firstTextBaseline) {
                Text("\(planes.count)").font(.system(size: 46, weight: .bold))
                Text("recorded types").font(.title.weight(.medium)).foregroundStyle(.secondary)
            }
            Text("Aircraft type recorded on \(logged) of \(report.trips.count) flights")
                .font(.subheadline).foregroundStyle(.secondary)
            HStack(spacing: 7) {
                ForEach(PassportMetrics.Metric.allCases) { option in
                    Button { metric = option } label: {
                        Text(option.rawValue)
                            .font(.subheadline.weight(.medium))
                            .lineLimit(1).minimumScaleFactor(0.75)
                            .foregroundStyle(metric == option ? Color.primary : Color.secondary)
                            .padding(.horizontal, 11).frame(minHeight: 36)
                            .background(Color.secondary.opacity(metric == option ? 0.10 : 0),
                                        in: .rect(cornerRadius: 12))
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(metric == option ? .isSelected : [])
                }
            }
            .padding(.bottom, 5)
            ForEach(rows) { row in
                rank(row, peak: peak)
            }
        }
    }

    private func rank(_ entry: PassportMetrics.Totals, peak: Int) -> some View {
        let fraction = CGFloat(entry.value(for: metric)) / CGFloat(peak)
        let value = display(entry)
        let layout = type.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 5))
            : AnyLayout(HStackLayout(spacing: 9))
        return layout {
            Text(entry.id).font(.subheadline.weight(.semibold))
                .lineLimit(type.isAccessibilitySize ? 2 : 1).minimumScaleFactor(0.70)
                .frame(width: type.isAccessibilitySize ? nil : 91, alignment: .leading)
            GeometryReader { g in
                RoundedRectangle(cornerRadius: 5).fill(Color.blue)
                    .frame(width: max(2, g.size.width * fraction))
            }
            .frame(height: 16)
            Text(value).font(.subheadline.monospacedDigit()).foregroundStyle(.secondary)
                .lineLimit(1).minimumScaleFactor(0.72)
                .frame(width: type.isAccessibilitySize ? nil : (metric == .flights ? 29 : 83), alignment: .trailing)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(entry.id), \(value)")
        .accessibilityIdentifier("aircraft.type." + entry.id)
    }

    private func display(_ entry: PassportMetrics.Totals) -> String {
        switch metric {
        case .flights: "\(entry.flights)"
        case .time: duration(entry.minutes)
        case .distance: library.preferences.distance(entry.miles)
        }
    }

    @ViewBuilder private var cabinAndSeat: some View {
        let cabin = report.ranked(.cabin)
        let seats = report.ranked(.seat)
        if !cabin.isEmpty || !seats.isEmpty {
            VStack(alignment: .leading, spacing: 17) {
                Text("Class and Seat").font(.title3.weight(.semibold))
                if !cabin.isEmpty { breakdown(cabin, field: .cabin) }
                if !cabin.isEmpty && !seats.isEmpty { Divider() }
                if !seats.isEmpty { breakdown(seats, field: .seat) }
            }
            Divider()
        }
    }

    private func breakdown(_ rows: [PassportMetrics.Totals], field: FlightReportStatistics.Rank) -> some View {
        let total = rows.reduce(0) { $0 + $1.flights }
        return VStack(alignment: .leading, spacing: 9) {
            Text(field.rawValue + " recorded on \(total) of \(report.trips.count) flights")
                .font(.footnote).foregroundStyle(.secondary)
            ForEach(Array(rows.enumerated()), id: \.element.id) { index, item in
                HStack {
                    RoundedRectangle(cornerRadius: 5)
                        .fill(field == .cabin ? Color.blue.opacity(min(1, 0.42 + Double(index) * 0.25)) :
                                [Color.green, .orange, .blue, .purple, .teal][index % 5])
                        .frame(width: 15, height: 15).accessibilityHidden(true)
                    Text(item.id)
                    Spacer()
                    Text("\(item.flights)").monospacedDigit()
                    Text((Double(item.flights) / Double(total)).formatted(.percent.precision(.fractionLength(0))))
                        .monospacedDigit().foregroundStyle(.secondary)
                        .frame(minWidth: type.isAccessibilitySize ? 88 : 54, alignment: .trailing)
                }
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("aircraft." + field.rawValue + "." + item.id)
            }
        }
    }

    private func registrations(_ entries: [PassportMetrics.Registration]) -> some View {
        VStack(alignment: .leading, spacing: 19) {
            Text("Most Frequent Tails").font(.title3.weight(.semibold))
            ForEach(entries) { item in
                let leading = entries.first?.id == item.id
                HStack {
                    VStack(alignment: .leading, spacing: 7) {
                        Text(item.id).font(leading ? .largeTitle.bold() : .headline)
                            .lineLimit(1).minimumScaleFactor(0.62)
                        if !item.caption.isEmpty {
                            Text(item.caption).font(.subheadline).foregroundStyle(.secondary)
                        }
                    }
                    Spacer(minLength: 6)
                    if leading && !type.isAccessibilitySize {
                        RegistrationProfile(registration: item.id, ink: .secondary)
                            .frame(maxWidth: 136)
                    }
                    Text(count(item.flights)).font(.subheadline)
                        .foregroundStyle(.secondary).monospacedDigit()
                }
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("aircraft.Registration." + item.id)
            }
        }
    }
}
