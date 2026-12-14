import SwiftUI

struct ArrivalReport: View {
    @Environment(\.dismiss) private var dismiss
    let report: PassportMetrics
    let period: String

    var body: some View {
        NavigationStack {
            List {
                Section {
                    HStack(alignment: .top, spacing: 14) {
                        score(duration(report.lateMinutes), caption: "Time lost", tint: .red)
                        score(duration(report.earlyMinutes), caption: "Time gained", tint: .flightGreen)
                    }
                    .padding(.vertical, 10)
                    GeometryReader { g in
                        let step = g.size.width / CGFloat(max(1, report.trips.count))
                        HStack(spacing: 0) {
                            Color.red.frame(width: step * CGFloat(report.late.count))
                            Color.flightGreen.frame(width: step * CGFloat(report.early.count))
                            Color.secondary.opacity(0.22).frame(width: step * CGFloat(report.unchanged))
                        }.clipShape(Capsule())
                    }.frame(height: 15).accessibilityHidden(true)
                    LabeledContent("Late", value: "\(report.late.count)")
                    LabeledContent("Early", value: "\(report.early.count)")
                    LabeledContent("No time change", value: "\(report.unchanged)")
                } header: {
                    Text(period + " · \(report.trips.count) arrivals")
                } footer: {
                    Text("Compared with scheduled arrival. Early arrivals are counted separately. Flights without recorded changes are included in No time change.")
                }
                if !report.late.isEmpty {
                    Section("Late arrivals") {
                        ForEach(report.late) { t in arrival(t, late: true) }
                    }
                }
                if !report.early.isEmpty {
                    Section("Early arrivals") {
                        ForEach(report.early) { t in arrival(t, late: false) }
                    }
                }
            }
            .navigationTitle("Delay Stats")
            .toolbar { ToolbarItem(placement: .confirmationAction) {
                Button("Done") { dismiss() }.accessibilityIdentifier("delays.close")
            } }
        }
    }

    private func score(_ value: String, caption: String, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(value).font(.largeTitle.bold()).foregroundStyle(tint)
                .monospacedDigit().lineLimit(1).minimumScaleFactor(0.55)
            Text(caption).font(.subheadline.weight(.medium))
        }.frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier(caption == "Time lost" ? "delays.lost" : "delays.gained")
    }

    private func arrival(_ t: Trip, late: Bool) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text(t.compact).font(.headline)
                Text(t.flight + " · " + t.from.time(t.departure, pattern: "d MMM yyyy"))
                    .font(.footnote).foregroundStyle(.secondary)
            }
            Spacer()
            Text((late ? "+" : "−") + duration(abs(t.arrivalDelay)))
                .font(.headline.monospacedDigit()).foregroundStyle(late ? Color.red : Color.flightGreen)
        }.accessibilityElement(children: .combine)
    }
}
