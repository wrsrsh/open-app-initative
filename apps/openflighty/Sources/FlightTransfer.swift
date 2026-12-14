import SwiftUI
import UniformTypeIdentifiers

struct FlightTransfer: View {
    @EnvironmentObject var library: FlightLibrary
    @State private var personal = false
    @State private var picking = false
    @State private var reading = false
    @State private var status: String?
    @State private var review: TransferReview?
    @State private var temporary: URL?
    private var count: Int { personal ? library.archive.trips.count : library.own.count }

    var body: some View {
        List {
            Section {
                Toggle("Passenger details and friends", isOn: $personal).accessibilityIdentifier("csv.personal")
                    .disabled(reading)
                Text(personal ?
                    "Includes all \(count) flights, seat, cabin and friend names. Only share this file with people you trust." :
                    "Includes \(count) personal flights. Friends’ flights are excluded. Seat and cabin are blank.")
                    .font(.subheadline).foregroundStyle(.secondary).accessibilityIdentifier("csv.scope")
                Button("Prepare CSV preview", systemImage: "doc.text.magnifyingglass") { prepare() }
                    .disabled(count == 0 || reading).accessibilityIdentifier("csv.prepare")
            } header: { Text("Export flight history") }
              footer: { Text("Booking codes, private notes, passport numbers and credentials are always excluded. Times use UTC.") }

            if reading { ProgressView("Checking the file…") }
            if let status { Text(status).font(.subheadline).accessibilityIdentifier("csv.status") }

            Section {
                Button("Import an OpenFlighty CSV", systemImage: "folder") { picking = true }
                    .disabled(reading).accessibilityIdentifier("csv.import")
                Text("Use the original column order. You’ll see new and duplicate flights before anything is added.")
                    .font(.subheadline).foregroundStyle(.secondary)
            } header: { Text("Local files") }
              footer: { Text("Imported flights are saved as manual itineraries. Sample labels are preserved.") }

            if library.testing || library.preferences.sampleMode {
                Section("Example file") {
                    Button("Add sample CSV record") {
                        let example = FlightCSV.example(at: library.now)
                        if library.archive.trips.contains(where: { $0.flightKey == example.flightKey }) {
                            status = "The example is already in your library."
                        } else if library.save(example) {
                            status = "Added a sample flight for Zoë. Include passenger details to preview it."
                        }
                    }.accessibilityIdentifier("csv.example")
                    Text("A fictional record with accented letters, quoted text and a formula-like value for testing spreadsheet exports.")
                        .font(.footnote).foregroundStyle(.secondary)
                }
            }
            Section("Other ways to import") {
                Label("Calendar review", systemImage: "calendar")
                Text("Choose Import Calendar from the flights menu to review future events. This is a one-time import.")
                Label("Forwarded itineraries", systemImage: "envelope")
                Text("Email forwarding is unavailable. You can enter the flight number and times manually.")
                Label("TripIt", systemImage: "arrow.triangle.2.circlepath")
                Text("There is no TripIt connection. Files you import here won’t update when a trip changes elsewhere.")
            }.font(.subheadline)
        }
        .navigationTitle("Flight archive").navigationBarTitleDisplayMode(.inline)
        .sheet(item: $review, onDismiss: cleanup) { value in
            FlightFileReview(value: value) { status = $0 }
        }
        .fileImporter(isPresented: $picking, allowedContentTypes: [.commaSeparatedText, .plainText]) { result in
            do {
                let url = try result.get()
                let existing = library.archive.trips
                reading = true
                status = nil
                Task {
                    defer { reading = false }
                    do {
                        let scanned = try await Task.detached {
                            let access = url.startAccessingSecurityScopedResource()
                            defer { if access { url.stopAccessingSecurityScopedResource() } }
                            let stream = try FileHandle(forReadingFrom: url)
                            defer { try? stream.close() }
                            let bytes = try stream.read(upToCount: FlightCSV.maxBytes + 1) ?? Data()
                            return try FlightCSV.scan(bytes, library: existing)
                        }.value
                        review = TransferReview(file: nil, scan: scanned)
                    } catch { status = error.localizedDescription }
                }
            } catch CocoaError.userCancelled {}
            catch { status = error.localizedDescription }
        }
    }

    private func prepare() {
        cleanup()
        let trips = library.sorted
        let include = personal
        reading = true
        status = nil
        Task {
            defer { reading = false }
            do {
                let result = try await Task.detached { try FlightCSV.prepare(trips, personal: include) }.value
                temporary = result.file
                review = TransferReview(file: result.file, scan: result.scan)
            } catch { status = error.localizedDescription }
        }
    }

    private func cleanup() {
        if let temporary { try? FileManager.default.removeItem(at: temporary) }
        temporary = nil
    }
}

private struct TransferReview: Identifiable {
    let id = UUID()
    let file: URL?
    let scan: FlightCSV.Scan
}

private struct FlightFileReview: View {
    @EnvironmentObject var library: FlightLibrary
    @Environment(\.dismiss) private var dismiss
    let value: TransferReview
    let report: (String) -> Void
    @State private var checked: String?
    @State private var selected = 0
    @State private var confirmation = false

    var body: some View {
        NavigationStack {
            List {
                Section {
                    if value.file != nil {
                        Label("\(value.scan.rows.count) records reopened", systemImage: "checkmark.circle.fill")
                            .foregroundStyle(Color.flightGreen).accessibilityIdentifier("csv.count")
                    } else {
                        Text("\(value.scan.newTrips.count) new · \(value.scan.duplicates) duplicates")
                            .accessibilityIdentifier("csv.count")
                    }
                    Text(FlightCSV.columns.joined(separator: " · ")).font(.footnote).foregroundStyle(.secondary)
                        .accessibilityIdentifier("csv.columns")
                } footer: { Text("UTF-8 with quoted fields. Leading formula characters are protected with an apostrophe.") }
                if let checked { Text(checked).font(.subheadline).accessibilityIdentifier("csv.checked") }
                if let file = value.file {
                    Section {
                        Button("Check import against this library", systemImage: "arrow.triangle.2.circlepath") {
                            do {
                                let parsed = try FlightCSV.scan(Data(contentsOf: file), library: library.archive.trips)
                                checked = "\(parsed.newTrips.count) new · \(parsed.duplicates) duplicates. No changes made."
                            } catch { checked = error.localizedDescription }
                        }.accessibilityIdentifier("csv.recheck")
                    }
                }
                if value.scan.rows.indices.contains(selected) {
                    let row = value.scan.rows[selected]
                    Section {
                        Stepper("Record \(selected + 1) of \(value.scan.rows.count)", value: $selected,
                                in: 0...(value.scan.rows.count - 1))
                        VStack(alignment: .leading, spacing: 8) {
                            Text(verbatim: row[0] + "   " + row[2] + " → " + row[3]).font(.headline)
                            Text(verbatim: row[1]).accessibilityIdentifier("csv.airline")
                            Text(verbatim: row[4] + "\n" + row[5]).font(.system(size: 14, design: .monospaced))
                                .accessibilityIdentifier("csv.utc")
                            Text(verbatim: "Seat  \(field(row[6]))   ·   Cabin  \(field(row[7]))\nAircraft  \(field(row[8]))   ·   Friend  \(field(row[9]))")
                                .font(.footnote).accessibilityIdentifier("csv.travelers")
                        }.textSelection(.enabled)
                    } header: { Text("File contents") }
                }
            }
            .navigationTitle(value.file == nil ? "Review import" : "CSV preview").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }.accessibilityIdentifier("csv.cancel")
                }
                ToolbarItem(placement: .confirmationAction) {
                    if let file = value.file {
                        ShareLink(item: file) { Label("Share", systemImage: "square.and.arrow.up") }
                            .accessibilityIdentifier("csv.share")
                    } else {
                        Button("Import") { confirmation = true }
                            .disabled(value.scan.newTrips.isEmpty).accessibilityIdentifier("csv.add")
                    }
                }
            }
            .onAppear {
                selected = value.scan.rows.firstIndex { $0[1].contains("\n") || $0[8].hasPrefix("'") } ?? 0
            }
            .confirmationDialog("Import \(value.scan.newTrips.count) flights?", isPresented: $confirmation, titleVisibility: .visible) {
                Button("Add flights") {
                    let existing = Set(library.archive.trips.map(\.flightKey))
                    let new = value.scan.newTrips.filter { !existing.contains($0.flightKey) }
                    library.archive.trips.append(contentsOf: new)
                    if new.contains(where: { $0.source == .example }) { library.preferences.sampleMode = true }
                    report("Added \(new.count) flights. Existing trips were kept.")
                    dismiss()
                }
            } message: {
                Text("New flights will be added to your library. Existing flights won’t be replaced.")
            }
        }
    }

    private func field(_ text: String) -> String { text.isEmpty ? "—" : text }
}
