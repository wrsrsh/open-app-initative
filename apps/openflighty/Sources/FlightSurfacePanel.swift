import SwiftUI

struct FlightSurfacePanel: View {
    @EnvironmentObject private var library: FlightLibrary
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var surfaces: FlightSurfaceCoordinator
    let id: UUID
    @State private var stage: FlightGlance.Demo?
    @State private var sampleID = UUID()
    @State private var rehearsing = false

    private var anchor: Date {
        let place = Airport.byCode["MSP"] ?? Airport.list[0]
        return place.instant(day: library.now, hour: 13, minute: 16)
    }
    private var date: Date {
        if let stage { return FlightGlance.demoTime(stage, flyingAt: anchor) }
        return library.now
    }
    private var displayed: FlightGlance? {
        if let stage { return FlightGlance.example(stage, at: date, id: sampleID) }
        return library.trip(id)?.glance
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    if let displayed {
                        Label(stage == nil ? "Widget preview" : "Sample preview · " + (stage?.rawValue ?? ""),
                              systemImage: "rectangle.3.group").font(.headline)
                        FlightGlanceCard(item: displayed, date: date)
                            .padding(18).background(Color(red: 0.055, green: 0.085, blue: 0.14),
                                                    in: RoundedRectangle(cornerRadius: 24))
                        HStack {
                            HStack(spacing: 7) {
                                Image(systemName: "airplane").foregroundStyle(.cyan)
                                Text(displayed.from)
                            }
                            Spacer()
                            Text(displayed.stale(date) ? "Stale" :
                                date < displayed.departure && !displayed.gate.isEmpty ? displayed.gate : displayed.to)
                        }.font(.caption.weight(.semibold)).foregroundStyle(.white)
                            .padding(.horizontal, 15).frame(width: 205, height: 40)
                            .background(Color.black, in: Capsule()).frame(maxWidth: .infinity)
                            .accessibilityHidden(true)
                        demoMenu
                        if stage == nil {
                            selectedControls(displayed)
                        } else {
                            Text("A fictional Minneapolis to Chicago trip. This rehearsal stays inside the app.")
                                .font(.footnote).foregroundStyle(.secondary)
                            Button("Return to my flight") { rehearsing = false; stage = nil }
                                .accessibilityIdentifier("surface.return")
                        }
                    } else {
                        ContentUnavailableView("Flight removed", systemImage: "airplane")
                    }
                }.padding(20)
            }.background(Color.flightBackground.ignoresSafeArea())
            .navigationTitle("Flight widgets").navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Done") { dismiss() }.accessibilityIdentifier("surface.done") }
        }
        .task(id: rehearsing) {
            guard rehearsing else { return }
            for step in FlightGlance.Demo.allCases {
                if Task.isCancelled { return }
                stage = step
                do { try await Task.sleep(for: .seconds(2)) } catch { return }
            }
            rehearsing = false
        }
    }

    private var demoMenu: some View {
        HStack(spacing: 12) {
            Menu {
                ForEach(FlightGlance.Demo.allCases) { phase in
                    Button(phase.rawValue) { rehearsing = false; stage = phase }
                }
            } label: {
                Label("Sample stages", systemImage: "chevron.up.chevron.down")
            }.accessibilityIdentifier("surface.demo")
            Spacer()
            Button(rehearsing ? "Pause" : "Play sequence", systemImage: rehearsing ? "pause.fill" : "play.fill") {
                rehearsing.toggle()
            }.accessibilityIdentifier("surface.play")
        }
        .font(.subheadline.weight(.medium))
        .padding(14).background(Color.surface, in: RoundedRectangle(cornerRadius: 16))
    }

    @ViewBuilder private func selectedControls(_ item: FlightGlance) -> some View {
        if item.finished(date) {
            Text("Tracking ends after arrival, diversion or cancellation.").foregroundStyle(.secondary)
        } else {
            let pinned = surfaces.current?.id == id
            Button {
                library.archive.settings.glanceID = pinned ? nil : id
            } label: {
                Label(pinned ? "Stop tracking" : "Track in widget", systemImage: pinned ? "xmark.circle" : "pin.fill")
                    .font(.headline).frame(maxWidth: .infinity, minHeight: 48)
            }.buttonStyle(.borderedProminent).accessibilityIdentifier("surface.pin")
            if pinned && !library.testing {
                Button("Start Live Activity", systemImage: "waveform.path.ecg") {
                    Task { await surfaces.start(item, testing: library.testing) }
                }.buttonStyle(.bordered).accessibilityIdentifier("surface.live")
            }
            if let message = surfaces.message {
                Text(message).font(.footnote).foregroundStyle(.secondary)
            }
            if library.testing {
                Text(pinned ? "Saved to the isolated preview. System widgets remain unchanged." :
                     surfaces.current == nil ? "No flight selected in this preview." : "Another flight is selected.")
                    .font(.subheadline).accessibilityIdentifier("surface.saved")
            } else {
                Text("Choose a flight here and add the tracked flight widget from your Home or Lock Screen. Times use airport time zones.")
                    .font(.footnote).foregroundStyle(.secondary)
                Text("Only the flight number, route, schedule, gate and status are shared with the widget. Opening the app updates the Live Activity from saved data.")
                    .font(.footnote).foregroundStyle(.secondary)
            }
        }
    }
}
