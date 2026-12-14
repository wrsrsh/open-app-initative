import SwiftUI

struct FlightRecoveryView: View {
    @EnvironmentObject private var library: FlightLibrary
    let review: FlightRescue
    @State private var replace = false
    @State private var keepValid = true

    var body: some View {
        NavigationStack {
            List {
                Section {
                    VStack(alignment: .leading, spacing: 12) {
                        Image(systemName: "externaldrive.badge.exclamationmark")
                            .font(.system(size: 36)).foregroundStyle(.orange)
                        Text("Your original file is intact").font(.title2.bold())
                        Text(review.original == nil
                             ? "OpenFlighty cannot read the file. Unlock your device, confirm there is space available and try again."
                             : "OpenFlighty couldn’t read the entire library. Review the flights below before starting a new library.")
                            .font(.subheadline).foregroundStyle(.secondary)
                    }.padding(.vertical, 8)
                    Button("Try opening again", systemImage: "arrow.clockwise") {
                        library.retryOpening()
                    }.accessibilityIdentifier("rescue.retry")
                }
                if review.original != nil {
                    Section {
                        LabeledContent("Recoverable", value: String(review.recovered.count))
                            .accessibilityIdentifier("rescue.count")
                        if let count = review.rejected {
                            LabeledContent("Skipped", value: String(count))
                        }
                        if !review.recovered.isEmpty {
                            Button("Recover valid flights", systemImage: "checkmark.circle") {
                                keepValid = true
                                replace = true
                            }.accessibilityIdentifier("rescue.keep")
                        }
                        Button("Start an empty library") {
                            keepValid = false
                            replace = true
                        }.accessibilityIdentifier("rescue.empty")
                    } footer: {
                        Text("A protected copy of the original file will be kept on this device. Settings, reminders and departure plans will reset.")
                    }
                    if !review.recovered.isEmpty {
                        Section("Recoverable flights") {
                            ForEach(review.recovered) { trip in
                                VStack(alignment: .leading, spacing: 5) {
                                    Text(trip.flight + "   " + trip.compact).font(.headline)
                                    Text(trip.from.time(trip.departure, pattern: "MMM d, yyyy") + "  ·  " + trip.travelerLabel)
                                        .font(.footnote).foregroundStyle(.secondary)
                                }.accessibilityElement(children: .combine)
                                    .accessibilityIdentifier("rescue.trip." + trip.flight)
                            }
                        }
                    }
                }
            }
            .navigationTitle("Library Recovery")
            .alert("Keep the original and continue?", isPresented: $replace) {
                Button("Cancel", role: .cancel) {}
                Button(keepValid ? "Recover" : "Start empty") { library.recover(validFlights: keepValid) }
            } message: {
                Text(keepValid ? "Only the verified flights will be copied into your new library." :
                    "Your original file will be stored in Profile under Preserved files.")
            }
        }
    }
}

struct PreservedFlightArchives: View {
    @EnvironmentObject private var library: FlightLibrary

    var body: some View {
        List {
            Section {
                ForEach(library.preserved, id: \.self) { file in
                    let timestamp = file.lastPathComponent.split(separator: "-").dropFirst().first
                    let created = timestamp.flatMap { TimeInterval(String($0)) }.map { Date(timeIntervalSince1970: $0) }
                    ShareLink(item: file) {
                        VStack(alignment: .leading, spacing: 4) {
                            Label("Original library", systemImage: "doc.badge.clock")
                            if let created {
                                Text(created.formatted(date: .abbreviated, time: .shortened))
                                    .font(.footnote).foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            } footer: {
                Text("These files are exact copies. They may contain booking codes, friends’ names and private notes. Keep them private. Erase all flight data removes these copies from this device.")
            }
        }.navigationTitle("Preserved files").navigationBarTitleDisplayMode(.inline)
    }
}
