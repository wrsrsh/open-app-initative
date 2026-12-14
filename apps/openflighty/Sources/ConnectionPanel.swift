import SwiftUI

struct ConnectionPanel: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var library: FlightLibrary
    let inbound: Trip
    let next: Trip
    let open: (Trip) -> Void
    @State private var added = 0
    private var planned: Int { Int(next.departure.timeIntervalSince(inbound.arrival) / 60) }
    private var estimated: Date { inbound.touchdown.addingTimeInterval(Double(added) * 60) }
    private var gap: Int { Int(next.takeoff.timeIntervalSince(estimated) / 60) }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    VStack(alignment: .leading, spacing: 16) {
                        leg(inbound, arriving: true)
                        Divider()
                        HStack(alignment: .center, spacing: 18) {
                            Image(systemName: "clock").font(.title2).foregroundStyle(.secondary).frame(width: 31)
                            VStack(alignment: .leading, spacing: 4) {
                                Text(gap < 0 ? duration(-gap) + " overlap" : duration(gap) + " between flights")
                                    .font(.system(size: 23, weight: .bold, design: .rounded))
                                    .foregroundStyle(gap < 0 ? Color.orange : Color.primary)
                                    .accessibilityIdentifier("connect.gap")
                                Text("Scheduled interval  " + duration(planned)).font(.footnote).foregroundStyle(.secondary)
                            }
                        }
                        Divider()
                        leg(next, arriving: false)
                    }.padding(18).background(Color.surface, in: RoundedRectangle(cornerRadius: 20))
                    VStack(alignment: .leading, spacing: 13) {
                        Text("What if arrival changes?").font(.headline)
                        Picker("Later arrival", selection: $added) {
                            Text("Saved").tag(0)
                            Text("+30m").tag(30)
                            Text("+1h 45m").tag(105)
                            Text("+2h 30m").tag(150)
                        }.pickerStyle(.segmented)
                        Stepper("Arrival adjustment  \(added) min", value: $added, in: -60...720, step: 5)
                            .font(.subheadline)
                        Text("This preview uses listed gate times. It doesn’t change the itinerary or predict whether you’ll make a connection.")
                            .font(.footnote).foregroundStyle(.secondary)
                    }.padding(18).background(Color.surface, in: RoundedRectangle(cornerRadius: 20))
                    Button { dismiss(); open(next) } label: {
                        Label("Open " + next.flight, systemImage: "airplane")
                            .font(.headline).frame(maxWidth: .infinity, minHeight: 46)
                    }.buttonStyle(.borderedProminent).accessibilityIdentifier("connect.open")
                }.padding(18)
            }.background(Color.flightBackground.ignoresSafeArea())
            .navigationTitle((FlightStop.kind(inbound, next)?.rawValue ?? "Stop") + " at " + inbound.destination)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Done") { dismiss() }.accessibilityIdentifier("connect.done") }
        }
    }

    private func leg(_ item: Trip, arriving: Bool) -> some View {
        let terminal = arriving ? item.arrivalTerminal : item.terminal
        let gate = arriving ? item.exitGate : item.gate
        return HStack(spacing: 14) {
            AirlineMark(flight: item.flight).scaleEffect(1.4).frame(width: 31)
            VStack(alignment: .leading, spacing: 4) {
                Text(item.flight + "   " + item.compact).font(.subheadline.weight(.semibold))
                Text((arriving ? "Arrive" : "Depart") + (terminal.isEmpty ? "" : " · Terminal " + terminal))
                    .font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 4) {
                Text(library.preferences.clock(arriving ? estimated : item.takeoff, at: inbound.to))
                    .font(.system(size: 22, weight: .semibold, design: .rounded))
                Text(gate.isEmpty ? "Gate pending" : "Gate " + gate).font(.caption)
            }
        }.lineLimit(1).minimumScaleFactor(0.73)
    }
}
