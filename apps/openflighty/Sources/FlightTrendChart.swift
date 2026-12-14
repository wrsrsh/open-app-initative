import SwiftUI

struct FlightTrendChart: View {
    let report: FlightReportStatistics
    let series: FlightReportStatistics.Group
    @State private var selected: String?
    private let accent = Color(red: 0.52, green: 0.35, blue: 0.98)

    private func shortLabel(_ label: String) -> String {
        guard series == .month, let number = Int(label.suffix(2)), (1...12).contains(number) else { return label }
        let month = Calendar(identifier: .gregorian).shortMonthSymbols[number - 1]
        let year = String(label.prefix(4).suffix(2))
        return month + " ’" + year
    }

    var body: some View {
        let rows = report.buckets(series)
        let high = max(1, rows.map(\.1).max() ?? 1)
        VStack(alignment: .leading, spacing: 10) {
            GeometryReader { g in
                let narrow: CGFloat = series == .month ? 49.0 : 36.0
                let cell = max(narrow, g.size.width / CGFloat(max(1, rows.count)))
                let width = cell * CGFloat(rows.count)
                ScrollView(.horizontal, showsIndicators: false) {
                    ZStack(alignment: .topLeading) {
                        grid(width: width)
                        if series != .weekday {
                            Path { path in
                                for (i, point) in rows.enumerated() {
                                    let p = CGPoint(x: (CGFloat(i) + 0.5) * cell, y: y(point.1, high: high))
                                    if i == 0 { path.move(to: p) }
                                    else { path.addLine(to: p) }
                                }
                            }.stroke(accent, style: StrokeStyle(lineWidth: 2.4, lineCap: .round, lineJoin: .round))
                        }
                        HStack(spacing: 0) {
                            ForEach(rows, id: \.0) { key, value in
                                bucket(key, count: value, width: cell, high: high)
                            }
                        }
                    }
                    .frame(width: width, height: 164)
                }
            }
            .frame(height: 164)
            if let key = selected, let row = rows.first(where: { $0.0 == key }) {
                let share = Double(row.1) / Double(max(1, report.trips.count))
                HStack {
                    Text(shortLabel(key)).fontWeight(.medium)
                    Spacer()
                    Text("\(row.1) flights")
                    Text(share.formatted(.percent.precision(.fractionLength(0))))
                        .foregroundStyle(.secondary).monospacedDigit()
                }
                .font(.subheadline)
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("trend.selection")
            }
        }
        .onChange(of: series) { _, _ in selected = nil }
    }

    private func y(_ n: Int, high: Int) -> CGFloat {
        134 - 108 * CGFloat(n) / CGFloat(high)
    }

    private func grid(width: CGFloat) -> some View {
        Path { shape in
            for i in 0...4 {
                let y = CGFloat(26 + i * 27)
                shape.move(to: CGPoint(x: 0, y: y))
                shape.addLine(to: CGPoint(x: width, y: y))
            }
        }.stroke(.secondary.opacity(0.24), style: StrokeStyle(lineWidth: 0.7, dash: [2, 4]))
    }

    private func bucket(_ key: String, count: Int, width: CGFloat, high: Int) -> some View {
        let top = y(count, high: high)
        let selectedHere = selected == key
        let color = selectedHere ? Color.cyan : accent
        return Button {
            selected = selectedHere ? nil : key
        } label: {
            ZStack(alignment: .topLeading) {
                if selectedHere {
                    RoundedRectangle(cornerRadius: 9).fill(accent.opacity(0.15)).frame(width: width, height: 164)
                }
                if series == .weekday {
                    let h = max(1.5, 134 - top)
                    RoundedRectangle(cornerRadius: 4)
                        .fill(color.gradient)
                        .frame(width: width * 0.63, height: h)
                        .position(x: width / 2, y: 134 - h / 2)
                } else {
                    Circle().fill(color)
                        .frame(width: selectedHere ? 11 : 7.5, height: selectedHere ? 11 : 7.5)
                        .position(x: width / 2, y: top)
                }
                Text("\(count)").font(.caption.bold()).monospacedDigit()
                    .position(x: width / 2, y: top - 14)
                Text(shortLabel(key)).font(.caption2.weight(.medium)).lineLimit(1).minimumScaleFactor(0.7)
                    .frame(width: width - 2).foregroundStyle(.secondary)
                    .position(x: width / 2, y: 151)
            }
            .frame(width: width, height: 164).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(key), \(count) flights")
        .accessibilityIdentifier("trend." + key)
        .accessibilityAddTraits(selectedHere ? .isSelected : [])
    }
}

struct FlightDistances: View {
    @EnvironmentObject private var library: FlightLibrary
    let stats: TripSummary

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(library.preferences.distance(stats.miles)).font(.largeTitle.weight(.bold))
                .monospacedDigit().lineLimit(1).minimumScaleFactor(0.6)
            let world = stats.equators.formatted(.number.precision(.fractionLength(1)))
            comparison(world + "× around Earth", ratio: stats.equators, symbol: "globe.americas.fill", tint: .blue)
            let moon = stats.lunarDistance.formatted(.percent.precision(.fractionLength(1)))
            comparison(moon + " to the Moon", ratio: stats.lunarDistance, symbol: "moon.fill", tint: .indigo)
        }.padding(.vertical, 6)
    }

    private func comparison(_ title: String, ratio: Double, symbol: String, tint: Color) -> some View {
        HStack(spacing: 6) {
            Image(systemName: symbol).font(.title3).foregroundStyle(.white)
                .frame(width: 28, height: 28).background(tint.gradient, in: Circle())
            Spacer(minLength: 2)
            Text(title).font(.footnote.weight(.semibold)).lineLimit(1)
                .minimumScaleFactor(0.72).padding(.trailing, 12)
        }
        .padding(4).frame(minHeight: 36)
        .background {
            GeometryReader { g in
                Capsule().fill(.indigo.opacity(0.42))
                    .frame(width: max(36, g.size.width * min(1, ratio)))
            }
        }
        .background(.secondary.opacity(0.12), in: Capsule())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
    }
}
