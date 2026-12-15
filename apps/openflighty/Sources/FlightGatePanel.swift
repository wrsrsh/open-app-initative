import SwiftUI

/// The two airport signs share one draft. Switching ends or closing the
/// keyboard never commits a partial assignment.
struct FlightGatePanel: View {
    @EnvironmentObject private var library: FlightLibrary
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var endpoint: FlightDay.Event
    @State private var draft: FlightGateDraft
    @State private var failure: String?
    @FocusState private var input: FlightGateDraft.Field?
    let trip: Trip

    init(trip: Trip, event: FlightDay.Event) {
        self.trip = trip
        _endpoint = State(initialValue: event)
        _draft = State(initialValue: FlightGateDraft(trip))
    }

    private var stop: FlightDay.Stop { FlightDay(trip, at: library.now).stop(for: endpoint) }
    private var fields: [FlightGateDraft.Field] { FlightGateDraft.fields(endpoint) }
    private var interrupted: Bool {
        guard let latest = library.trip(trip.id) else { return true }
        return !FlightGateDraft(latest).available
    }

    var body: some View {
        NavigationStack {
            ScrollViewReader { scroller in
                ScrollView {
                    if interrupted {
                        ContentUnavailableView("Gate details unavailable", systemImage: "exclamationmark.triangle",
                                               description: Text("Check the current flight status with the airline."))
                    } else {
                        VStack(alignment: .leading, spacing: 15) {
                            tabs
                            airportSign
                            if draft.editable {
                                VStack(spacing: 0) {
                                    ForEach(fields, id: \.self) { field in
                                        if field != fields.first { Divider().padding(.leading, 14) }
                                        entry(field).id(field)
                                    }
                                }
                                .background(Color.surface, in: .rect(cornerRadius: 17))
                            }
                            if let invalid = draft.invalidField {
                                Text(invalid.title + " · " + FlightGateDraft.Issue.invalid.localizedDescription)
                                    .font(.subheadline).foregroundStyle(.red)
                                    .accessibilityIdentifier("gates.validation")
                            }
                            if let failure {
                                Text(failure).font(.subheadline).foregroundStyle(.red)
                                    .accessibilityIdentifier("gates.failure")
                            }
                            Label(source, systemImage: "info.circle")
                                .font(.footnote).foregroundStyle(.secondary)
                                .accessibilityIdentifier("gates.source")
                        }.padding(16)
                    }
                }
                .scrollDismissesKeyboard(.interactively)
                .onChange(of: input) { _, field in
                    guard let field else { return }
                    // Next may focus a field that was below the keyboard.
                    withAnimation { scroller.scrollTo(field, anchor: .center) }
                }
            }
            .background(Color.flightBackground.ignoresSafeArea())
            .navigationTitle("Gates & Baggage")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(draft.editable ? "Cancel" : "Done") { dismiss() }
                        .accessibilityIdentifier("gates.close")
                }
                if draft.editable && !interrupted {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Save") { save() }
                            .disabled(draft.changed.isEmpty || draft.invalidField != nil)
                            .accessibilityIdentifier("gates.save")
                    }
                }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Done") { input = nil }.accessibilityIdentifier("gates.keyboardDone")
                }
            }
        }
    }

    private var source: String {
        let notice = " Leave unknowns blank and confirm assignments with your airline."
        switch trip.source {
        case .manual: return "Manual flight. Changes stay on this device." + notice
        case .example: return "Sample flight. Changes affect this saved example only." + notice
        case .calendar: return "Changes stay in OpenFlighty. The calendar event stays unchanged." + notice
        case .provider: return "Saved provider report. Use Flight updates to refresh. A dash means no assignment was recorded."
        }
    }

    private var tabs: some View {
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout()) : AnyLayout(HStackLayout(spacing: 5))
        return layout {
            ForEach(FlightDay.Event.allCases) { event in
                let place = event == .departure ? trip.origin : trip.destination
                Button {
                    input = nil
                    endpoint = event
                } label: {
                    VStack(spacing: 2) {
                        Text(place).font(.headline)
                        Text(event.rawValue).font(.caption.weight(.medium))
                    }
                    .frame(maxWidth: .infinity, minHeight: 50)
                    .background(endpoint == event ? Color.surface : Color.clear, in: .rect(cornerRadius: 11))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(event.rawValue + " at " + place)
                .accessibilityAddTraits(event == endpoint ? .isSelected : [])
                .accessibilityIdentifier("gates." + event.rawValue.lowercased())
            }
        }
        .padding(4)
        .background(Color.secondary.opacity(0.14), in: .rect(cornerRadius: 14))
    }

    private var airportSign: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12))
            : AnyLayout(HStackLayout(alignment: .top, spacing: 10))
        let airport = stop.airport
        return VStack(alignment: .leading, spacing: 14) {
            HStack {
                Label(trip.flight + " · " + airport.code, systemImage: endpoint == .departure ? "airplane.departure" : "airplane.arrival")
                    .font(.title3.bold())
                Spacer(minLength: 4)
                Image(systemName: "arrow.up.right").font(.title.bold()).foregroundStyle(Color.runway)
                    .rotationEffect(.degrees(endpoint == .arrival ? 90 : 0)).accessibilityHidden(true)
            }
            VStack(alignment: .leading, spacing: 3) {
                Text(stop.shortName).font(.subheadline.weight(.medium))
                Text(stop.clock(hour24: library.preferences.hour24) + " · " + stop.dateAndZone)
                    .font(.footnote).foregroundStyle(.white.opacity(0.8))
            }
            Divider().overlay(Color.white.opacity(0.4))
            layout {
                ForEach(fields, id: \.self) { field in
                    let value = draft.value(field)
                    VStack(alignment: .leading, spacing: 5) {
                        Text(field.title).font(.caption.weight(.semibold))
                        Text(value.isEmpty ? "—" : value)
                            .font(.title2.bold().monospacedDigit())
                            .foregroundStyle(value.isEmpty ? Color.white : Color.runway)
                            .fixedSize(horizontal: false, vertical: true)
                    }.frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
        .padding(17)
        .foregroundStyle(.white)
        .background(Color(red: 0.075, green: 0.13, blue: 0.21), in: .rect(cornerRadius: 19))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(airport.name + ", " + draft.description(endpoint))
        .accessibilityIdentifier("gates.sign")
    }

    private func entry(_ field: FlightGateDraft.Field) -> some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 5))
            : AnyLayout(HStackLayout(spacing: 12))
        let binding = Binding(get: { draft[field] }, set: { draft[field] = $0 })
        return layout {
            Text(field.title).font(.body.weight(.medium))
            HStack(spacing: 2) {
                TextField("Unknown", text: binding)
                    .autocorrectionDisabled().textInputAutocapitalization(.characters)
                    .multilineTextAlignment(typeSize.isAccessibilitySize ? .leading : .trailing)
                    .focused($input, equals: field)
                    .submitLabel(field == fields.last ? .done : .next)
                    .onSubmit {
                        if let index = fields.firstIndex(of: field), index + 1 < fields.count {
                            input = fields[index + 1]
                        } else { input = nil }
                    }
                    .frame(minHeight: 44)
                    .accessibilityLabel(endpoint.rawValue + " " + field.title)
                    .accessibilityIdentifier("gates.input." + field.rawValue)
                if !draft[field].isEmpty {
                    Button { draft[field] = "" } label: {
                        Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
                            .frame(width: 44, height: 44).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Clear " + field.title)
                    .accessibilityIdentifier("gates.clear." + field.rawValue)
                }
            }
        }
        .padding(.leading, 14).padding(.trailing, draft[field].isEmpty ? 14 : 2).padding(.vertical, 5)
    }

    private func save() {
        input = nil
        do {
            try library.saveGateDetails(draft)
            dismiss()
        } catch {
            failure = error.localizedDescription
        }
    }
}
