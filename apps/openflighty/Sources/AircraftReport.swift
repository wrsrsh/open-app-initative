import SwiftUI

struct AircraftReport: View {
    @EnvironmentObject private var library: FlightLibrary
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var type
    let report: PassportMetrics
    let period: String
    @State private var metric = PassportMetrics.Metric.flights

    private let skyInk = Color(red: 0.025, green: 0.12, blue: 0.25)

    var body: some View {
        let aircraft = report.ranked(.aircraft)
        NavigationStack {
            ScrollViewReader { reader in
                ScrollView {
                    VStack(spacing: 0) {
                        sky(aircraft, reader: reader)
                        VStack(alignment: .leading, spacing: 22) {
                            if !aircraft.isEmpty {
                                types(aircraft).id("types")
                                Divider()
                            }
                            breakdown("Class", field: .cabin)
                            breakdown("Seat", field: .seat)
                            breakdown("Registration", field: .registration)
                            Text("Rankings include recorded details only. Seat numbers are shown as entered.")
                                .font(.footnote).foregroundStyle(.secondary)
                        }.padding(20)
                    }
                }
            }
            .navigationTitle("Aircraft Stats")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) {
                Button("Done") { dismiss() }.accessibilityIdentifier("aircraft.close")
            } }
        }
    }

    private func sky(_ planes: [PassportMetrics.Totals], reader: ScrollViewProxy) -> some View {
        let tails = report.ranked(.registration)
        let logged = planes.reduce(0) { $0 + $1.flights }
        return VStack(alignment: .leading, spacing: 14) {
            Text(period).font(.caption.weight(.bold)).padding(.vertical, 7).padding(.horizontal, 11)
                .background(.white.opacity(0.55), in: .capsule)
            HStack(alignment: .top) {
                fact("Types", "\(planes.count)")
                fact("Flights", "\(logged)")
                fact("Tail numbers", "\(tails.count)")
            }
            if let leader = planes.first {
                Text("Most flown aircraft").font(.headline).padding(.top, 8)
                Text(leader.id).font(.largeTitle.weight(.medium)).lineLimit(1).minimumScaleFactor(0.6)
                Text("\(leader.flights) flights · \(duration(leader.minutes))")
                    .font(.subheadline).opacity(0.74)
                AirframeIllustration(type: leader.id).shadow(color: .black.opacity(0.21), radius: 6, y: 5)
                ForEach(Array(planes.dropFirst().prefix(2))) { item in
                    HStack {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(item.id).font(.subheadline.weight(.semibold))
                            Text("\(item.flights) flights").font(.caption)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        AirframeIllustration(type: item.id).frame(maxWidth: 174)
                    }
                }
                if let frequent = tails.first {
                    HStack {
                        Image(systemName: "airplane").font(.title2)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(frequent.flights == 1 ? "Recorded registration" : "Most frequent registration")
                                .font(.caption.weight(.medium))
                            Text(frequent.id + "  ·  " + (frequent.flights == 1 ? "1 flight" : "\(frequent.flights) flights"))
                                .font(.headline.monospacedDigit())
                        }
                        Spacer()
                    }.padding(11)
                        .background(.white.opacity(0.23), in: RoundedRectangle(cornerRadius: 12))
                }
                Button { reader.scrollTo("types", anchor: .top) } label: {
                    HStack {
                        Text("Aircraft Types").font(.headline)
                        Spacer()
                        Image(systemName: "arrow.down")
                    }
                    .padding(.horizontal, 13).frame(minHeight: 44)
                    .background(.white.opacity(0.4), in: .rect(cornerRadius: 13))
                }.accessibilityIdentifier("aircraft.types")
            } else {
                Text("No aircraft types recorded").font(.headline)
                    .padding(.vertical, 26)
            }
        }
        .padding(20).frame(maxWidth: .infinity, alignment: .leading)
        .foregroundStyle(skyInk).buttonStyle(.plain)
        .background(LinearGradient(colors: [Color(red: 0.87, green: 0.94, blue: 1),
                                             Color(red: 0.68, green: 0.84, blue: 1),
                                             Color(red: 0.36, green: 0.68, blue: 0.93)],
                                   startPoint: .topTrailing, endPoint: .bottomLeading))
    }

    private func fact(_ name: String, _ value: String) -> some View {
        VStack(alignment: .leading) {
            Text(name).font(.caption.weight(.medium))
            Text(value).font(.title2.weight(.medium)).monospacedDigit()
        }.frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private func types(_ planes: [PassportMetrics.Totals]) -> some View {
        let rows = report.ranked(.aircraft, by: metric)
        let peak = max(1, rows.first?.value(for: metric) ?? 1)
        return VStack(alignment: .leading, spacing: 12) {
            Text("Aircraft Types").font(.title2.bold())
            HStack(alignment: .firstTextBaseline) {
                Text("\(planes.count)").font(.largeTitle.bold())
                Text("recorded types").font(.headline).foregroundStyle(.secondary)
            }
            Picker("Rank by", selection: $metric) {
                ForEach(PassportMetrics.Metric.allCases) { option in
                    Text(option.rawValue).tag(option)
                }
            }.pickerStyle(.segmented)
            ForEach(rows) { entry in
                let fraction = Double(entry.value(for: metric)) / Double(peak)
                let value = display(entry)
                let layout = type.isAccessibilitySize
                    ? AnyLayout(VStackLayout(alignment: .leading, spacing: 5))
                    : AnyLayout(HStackLayout(spacing: 9))
                layout {
                    Text(entry.id).font(.subheadline.weight(.semibold))
                        .lineLimit(type.isAccessibilitySize ? 2 : 1)
                        .minimumScaleFactor(0.7)
                        .frame(width: type.isAccessibilitySize ? nil : 112, alignment: .leading)
                    GeometryReader { g in
                        Capsule().fill(Color.blue.gradient)
                            .frame(width: max(2, g.size.width * fraction))
                    }.frame(height: 11)
                    Text(value).font(.subheadline.monospacedDigit()).foregroundStyle(.secondary)
                        .lineLimit(1).minimumScaleFactor(0.75)
                        .frame(width: type.isAccessibilitySize ? nil : (metric == .flights ? 27 : 80), alignment: .trailing)
                }
                .accessibilityElement(children: .combine)
                .accessibilityLabel("\(entry.id), \(value)")
                .accessibilityIdentifier("aircraft.type." + entry.id)
            }
        }
    }

    private func display(_ entry: PassportMetrics.Totals) -> String {
        switch metric {
        case .flights: "\(entry.flights)"
        case .time: duration(entry.minutes)
        case .distance: library.preferences.distance(entry.miles)
        }
    }

    @ViewBuilder private func breakdown(_ title: String, field: FlightReportStatistics.Rank) -> some View {
        let rows = report.ranked(field)
        let total = rows.reduce(0) { $0 + $1.flights }
        if total > 0 {
            VStack(alignment: .leading, spacing: 10) {
                Text(title).font(.title3.bold())
                Text("Recorded on \(total) of \(report.trips.count) flights")
                    .font(.caption).foregroundStyle(.secondary)
                ForEach(Array(rows.enumerated()), id: \.element.id) { index, item in
                    HStack {
                        RoundedRectangle(cornerRadius: 3)
                            .fill(field == .cabin ? Color.blue.opacity(max(0.35, 1 - Double(index) * 0.16)) :
                                    [Color.teal, .orange, .indigo, .green, .blue][index % 5])
                            .frame(width: 12, height: 12).accessibilityHidden(true)
                        Text(item.id)
                        Spacer()
                        Text("\(item.flights)").fontWeight(.semibold).monospacedDigit()
                        Text((Double(item.flights) / Double(total)).formatted(.percent.precision(.fractionLength(0))))
                            .monospacedDigit().foregroundStyle(.secondary)
                            .frame(minWidth: type.isAccessibilitySize ? 88 : 54, alignment: .trailing)
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("aircraft." + field.rawValue + "." + item.id)
                }
                Divider()
            }
        }
    }
}
