import SwiftUI

struct DeparturePlanner: View {
    @EnvironmentObject var library: FlightLibrary
    @Environment(\.dismiss) private var dismiss
    let trip: Trip
    @State var plan: DeparturePlan
    @State private var activities = false
    @State private var change = 0
    private var departure: Date { trip.takeoff.addingTimeInterval(Double(change) * 60) }
    private var leave: Date { plan.leave(before: departure) }

    private func clock(_ date: Date) -> String {
        library.preferences.clock(date, at: trip.from)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 25) {
                    line(time: leave, id: "leave") {
                        HStack {
                            Text("Leave").font(.headline)
                            Spacer()
                            Label(duration(plan.total), systemImage: "clock")
                                .accessibilityIdentifier("plan.total")
                                .font(.subheadline.weight(.semibold)).foregroundStyle(.secondary)
                        }
                        drive
                    }
                    line(time: plan.arrive(before: departure), id: "arrive") {
                        HStack {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("Arrive").font(.headline)
                                Text(trip.from.name).font(.caption).foregroundStyle(.secondary)
                                if !trip.terminal.isEmpty {
                                    Text("Terminal " + trip.terminal).font(.caption).foregroundStyle(.secondary)
                                }
                            }
                            Spacer()
                            Button { activities = true } label: {
                                Image(systemName: "slider.horizontal.3").frame(width: 40, height: 40)
                                    .background(.primary.opacity(0.12), in: Circle())
                            }.accessibilityIdentifier("plan.activities").accessibilityLabel("Select activities")
                        }
                        airportCard
                    }
                    line(time: departure, id: "depart") {
                        Text("Depart").font(.headline)
                        Text(trip.flight + "  ·  " + trip.compact).font(.subheadline).foregroundStyle(.secondary)
                        if trip.source == .example {
                            Button(change == 0 ? "Delay sample by 15 min" : "Undo sample delay") {
                                change = change == 0 ? 15 : 0
                            }.font(.subheadline.weight(.medium)).accessibilityIdentifier("plan.shift")
                        }
                    }
                    notifications
                    if library.archive.plans?[trip.id] != nil {
                        Button("Remove plan", role: .destructive) {
                            library.savePlan(nil, for: trip.id)
                            dismiss()
                        }.accessibilityIdentifier("plan.remove")
                    }
                }.padding(.horizontal, 18).padding(.vertical, 24)
            }
            .background(Color.flightBackground.ignoresSafeArea())
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button { dismiss() } label: { Image(systemName: "xmark") }
                        .accessibilityIdentifier("plan.cancel").accessibilityLabel("Cancel")
                }
                ToolbarItem(placement: .principal) {
                    VStack(spacing: 2) {
                        Text("Plan When to Leave").font(.headline)
                        Text(trip.compact + " · " + trip.from.time(departure, pattern: "EEE, MMM d").uppercased())
                            .font(.caption.weight(.medium)).foregroundStyle(.secondary)
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button { save() } label: { Image(systemName: "checkmark") }
                        .accessibilityIdentifier("plan.save").accessibilityLabel("Save plan")
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .sheet(isPresented: $activities) { activitySheet }
        }.presentationDetents([.large])
    }

    private func line<Content: View>(time: Date, id: String, @ViewBuilder content: () -> Content) -> some View {
        HStack(alignment: .top, spacing: 13) {
            VStack(alignment: .trailing, spacing: 4) {
                Text(clock(time)).font(.system(size: 17, weight: .bold, design: .rounded))
                    .minimumScaleFactor(0.76).lineLimit(1).accessibilityIdentifier("plan." + id)
                if !trip.from.calendar.isDate(time, inSameDayAs: departure) {
                    Text(trip.from.time(time, pattern: "MMM d")).font(.caption).foregroundStyle(.secondary)
                }
            }.frame(width: 83, alignment: .trailing)
            VStack(alignment: .leading, spacing: 11, content: content).frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var drive: some View {
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 11) {
                Label("From " + trip.from.city, systemImage: "mappin.circle.fill")
                    .font(.subheadline.weight(.medium)).foregroundStyle(.white)
                valueMenu("Drive", symbol: "car.fill", id: "drive", value: $plan.drive, choices: 0...180)
            }
            .foregroundStyle(.white).padding(15)
            .background(LinearGradient(colors: [Color(red: 0.11, green: 0.33, blue: 0.43),
                                                Color(red: 0.13, green: 0.18, blue: 0.28)], startPoint: .topTrailing, endPoint: .bottomLeading))
            valueMenu("Buffer", symbol: "plus", id: "buffer", value: $plan.buffer, choices: 0...90)
                .padding(.horizontal, 15).padding(.vertical, 4).background(Color.surface)
        }.clipShape(RoundedRectangle(cornerRadius: 17))
    }

    private func valueMenu(_ label: String, symbol: String, id: String, value: Binding<Int>, choices: ClosedRange<Int>) -> some View {
        Menu {
            ForEach(Array(stride(from: choices.lowerBound, through: choices.upperBound, by: 5)), id: \.self) { minutes in
                Button("\(minutes) min") { value.wrappedValue = minutes }
            }
        } label: {
            HStack(spacing: 7) {
                Image(systemName: symbol)
                Text(label)
                Spacer()
                Text(duration(value.wrappedValue)).fontWeight(.semibold)
                Image(systemName: "chevron.up.chevron.down").font(.caption)
            }.frame(minHeight: 37).contentShape(Rectangle())
        }.buttonStyle(.plain).font(.subheadline).accessibilityIdentifier("plan." + id)
    }

    private var airportCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("Airport", systemImage: "airplane.circle.fill").font(.subheadline.weight(.semibold))
            stepper(value: plan.airportMinutes, id: "airport", size: 25) { plan.setAirportTotal($0) }
            if plan.showSteps {
                ForEach(plan.selected) { item in
                    Divider()
                    Label(item.rawValue, systemImage: item.icon).font(.subheadline.weight(.medium))
                    stepper(value: plan.steps[item] ?? 0, id: item.id, size: 18) { plan.setMinutes($0, for: item) }
                    Text("Start " + clock(plan.begin(item, before: departure))).font(.caption).foregroundStyle(.secondary)
                }
                if plan.extra > 0 { Text(duration(plan.extra) + " unallocated").font(.subheadline).foregroundStyle(.secondary) }
            }
            Divider()
            Button(plan.showSteps ? "Switch to total" : "Show individual steps") { plan.showSteps.toggle() }
                .font(.subheadline.weight(.medium)).accessibilityIdentifier("plan.mode")
        }.padding(15).background(Color.surface, in: RoundedRectangle(cornerRadius: 18))
    }

    private func stepper(value: Int, id: String, size: CGFloat, update: @escaping (Int) -> Void) -> some View {
        HStack(spacing: 8) {
            Text(duration(value)).font(.system(size: size, weight: .semibold, design: .rounded))
                .lineLimit(1).minimumScaleFactor(0.7).accessibilityIdentifier("plan.minutes." + id)
            Spacer(minLength: 2)
            HStack(spacing: 0) {
                Button { update(max(0, value - 5)) } label: { Image(systemName: "minus").frame(width: 37, height: 37) }
                    .disabled(value <= 0).accessibilityIdentifier("plan.minus." + id).accessibilityLabel("Reduce " + id)
                Divider().frame(height: 17)
                Button { update(value + 5) } label: { Image(systemName: "plus").frame(width: 37, height: 37) }
                    .disabled(value >= 720).accessibilityIdentifier("plan.plus." + id).accessibilityLabel("Increase " + id)
            }.background(.primary.opacity(0.08), in: Capsule()).buttonStyle(.plain)
        }
    }

    private var activitySheet: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(AirportStep.allCases) { step in
                        Button {
                            plan.toggle(step)
                            plan.showSteps = true
                        } label: {
                            HStack {
                                Label(step.rawValue, systemImage: step.icon)
                                Spacer()
                                if let value = plan.steps[step] {
                                    Text(duration(value)).foregroundStyle(.secondary)
                                    Image(systemName: "checkmark").foregroundStyle(Color.flightBlue)
                                }
                            }.contentShape(Rectangle())
                        }.buttonStyle(.plain).accessibilityIdentifier("plan.toggle." + step.id)
                            .accessibilityAddTraits(plan.steps[step] == nil ? [] : .isSelected)
                    }
                } footer: { Text("Airport time  " + duration(plan.airportMinutes)) }
            }.navigationTitle("Select Activities").navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Done") { activities = false }.accessibilityIdentifier("plan.activities.done") }
        }.presentationDetents([.large])
    }

    private var notifications: some View {
        VStack(alignment: .leading, spacing: 12) {
            Toggle(isOn: $plan.notify) {
                Label("Leave at " + clock(leave), systemImage: "bell.fill")
                    .font(.headline).accessibilityIdentifier("plan.reminder")
            }
            Text(trip.source == .example ? "Sample reminder only. No notification will be sent." :
                library.preferences.notifications && trip.alertLevel != "Off" ? "Based on your saved departure time." :
                "Turn on flight reminders in Profile and choose Basics or All to receive this reminder.")
            Text("Use your own travel estimates. This plan does not include live traffic or airport wait times.")
        }.font(.footnote).padding(16).background(Color.surface, in: RoundedRectangle(cornerRadius: 18))
    }

    private func save() {
        guard var current = library.trip(trip.id) else { dismiss(); return }
        if change != 0 && current.source == .example {
            current.delay += change
            current.arrivalDelay += change
            guard library.save(current) else { return }
        }
        library.savePlan(plan, for: current.id)
        dismiss()
    }
}
