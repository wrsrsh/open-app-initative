import SwiftUI

struct FlightReportPanel: View {
    @EnvironmentObject var library: FlightLibrary
    @Environment(\.dismiss) private var dismiss
    let id: UUID
    @State private var response = ""
    @State private var problem = false
    @State private var working = false

    var body: some View {
        NavigationStack {
            if let trip = library.trip(id) {
                List {
                    Section {
                        HStack(alignment: .top) {
                            AirlineMark(flight: trip.flight).scaleEffect(1.35).padding(.top, 7)
                            VStack(alignment: .leading, spacing: 5) {
                                Text(trip.compact).font(.system(size: 24, weight: .bold, design: .rounded))
                                    .accessibilityIdentifier("report.route")
                                Text(trip.flight + "  ·  " + trip.from.time(trip.departure, pattern: "MMM d, yyyy"))
                                    .font(.subheadline).foregroundStyle(.secondary)
                            }
                            Spacer()
                            if !trip.gate.isEmpty {
                                Label(trip.gate, systemImage: "arrow.up.right").font(.headline)
                                    .padding(8).foregroundStyle(.black).background(Color.runway, in: RoundedRectangle(cornerRadius: 9))
                                    .accessibilityElement(children: .ignore).accessibilityLabel(trip.gate)
                                    .accessibilityIdentifier("report.gate")
                            }
                        }
                        LabeledContent("Source", value: source(trip))
                        LabeledContent("Last update", value: trip.refreshed.map {
                            trip.from.time($0, pattern: "MMM d, HH:mm z")
                        } ?? "Schedule only")
                        Label(trip.hasPosition(at: library.now) ? "Observed position" : "Position estimated from schedule",
                              systemImage: trip.hasPosition(at: library.now) ? "location.fill" : "clock")
                            .font(.subheadline.weight(.medium)).foregroundStyle(Color.flightBlue)
                            .accessibilityIdentifier("report.position")
                    } footer: {
                        Text("Aircraft positions older than 20 minutes are hidden. Check boarding and gate changes with the airline.")
                    }
                    if !response.isEmpty {
                        Section {
                            Text(response).font(.subheadline.weight(.medium))
                                .foregroundStyle(problem ? Color.orange : Color.flightGreen)
                                .accessibilityIdentifier("report.response")
                        }
                    }
                    if trip.source == .example && trip.origin == "HND" && trip.destination == "SFO" {
                        Section {
                            ForEach(SampleReport.allCases) { example in
                                Button(example.label) {
                                    do { apply(try example.apply(to: trip, now: library.now), previous: trip) }
                                    catch { fail(error) }
                                }.accessibilityIdentifier("report." + example.id)
                            }
                        } header: { Text("Sample updates") }
                          footer: { Text("These fictional updates affect this sample trip only. No network request is sent.") }
                    } else if trip.source == .provider {
                        Section {
                            Button("Refresh status", systemImage: "arrow.clockwise") {
                                working = true
                                Task {
                                    defer { working = false }
                                    do {
                                        guard !library.testing else { throw ReportIssue.offline }
                                        let update = try await AirlineService.shared.refresh(trip, key: library.providerKey)
                                        apply(update, previous: trip)
                                    } catch { fail(error) }
                                }
                            }.disabled(working)
                            if working { ProgressView() }
                        }
                    }
                }
                .navigationTitle("Flight updates").navigationBarTitleDisplayMode(.inline)
                .toolbar { Button("Done") { dismiss() }.accessibilityIdentifier("report.done") }
            } else { ContentUnavailableView("Flight removed", systemImage: "airplane") }
        }
    }

    private func source(_ trip: Trip) -> String {
        switch trip.source {
        case .example: "Sample itinerary"
        case .calendar: "Imported calendar"
        case .manual: "Manual entry"
        case .provider: "Aviationstack"
        }
    }

    private func apply(_ next: Trip, previous: Trip) {
        guard library.trip(id) == previous, library.save(next) else {
            response = "The itinerary changed. Reopen it to refresh."
            problem = true
            return
        }
        response = "Saved the \(next.compact) update. Passenger details are unchanged."
        problem = false
    }

    private func fail(_ error: Error) {
        problem = true
        response = error.localizedDescription
    }
}
