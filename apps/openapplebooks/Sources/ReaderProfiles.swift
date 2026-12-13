import SwiftUI
import LocalAuthentication

/// Local profile selection only. Neither the app nor its scanner accepts account credentials.
enum ReaderConfirmation {
    static var requiresDevice: Bool {
        !Bookshelf.isStudying && LAContext().canEvaluatePolicy(.deviceOwnerAuthentication, error: nil)
    }

    static func check(_ purpose: String, deviceRequired: Bool) async -> Bool {
        if Bookshelf.isStudying {
            // The playback fixture has a different preferences domain and no real account.
            do { try await Task.sleep(for: .seconds(1.8)) } catch { return false }
            return true
        }
        guard deviceRequired else { return true }
        let context = LAContext()
        do {
            return try await context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: purpose)
        } catch { return false }
    }
}

struct ReaderReturn: View {
    @Environment(Bookshelf.self) private var shelf
    @Environment(\.dismiss) private var dismiss
    @State private var selected = false
    @State private var disclosure = false
    @State private var confirming = false
    @State private var pending = false
    @State private var error = false
    @State private var attempt: Task<Void, Never>?
    @State private var authenticate = false

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 18) {
                Text(confirming ? "Return to your library" : "Choose a local reader")
                    .font(.system(.title2, design: .serif, weight: .bold))
                if confirming {
                    Text(authenticate ? "Confirm on this iPhone to switch from Guest to your saved reader." :
                            "Your books, notes and reading history will return. This device has no active verification for this profile.")
                        .foregroundStyle(.secondary)
                    Label("On My iPhone", systemImage: "books.vertical").font(.headline)
                        .accessibilityIdentifier("reader-device")
                    Button(disclosure ? "Hide details" : "What happens to guest activity?") { disclosure.toggle() }
                        .font(.footnote.weight(.semibold)).accessibilityIdentifier("reader-disclosure")
                    if disclosure {
                        Text("Guest collections, notes and pages stay in Guest. Open Guest again to pick up where you left off.")
                            .font(.footnote).foregroundStyle(.secondary).accessibilityIdentifier("reader-separate")
                    }
                } else {
                    Text("You’re reading as a guest. Your guest activity stays in a separate local library.")
                        .foregroundStyle(.secondary)
                    Button { selected.toggle() } label: {
                        HStack(spacing: 14) {
                            Image(systemName: "person.crop.circle.fill").font(.largeTitle)
                            Text("Saved reader").font(.headline)
                            Spacer()
                            Image(systemName: selected ? "checkmark.circle.fill" : "circle").font(.title2)
                        }.padding().background(.quaternary, in: .rect(cornerRadius: 13))
                    }.buttonStyle(.plain).accessibilityIdentifier("reader-local")
                        .accessibilityAddTraits(selected ? [.isSelected] : [])
                }
                if error {
                    Text("Couldn’t confirm this switch. Your guest library is still open.")
                        .font(.footnote).foregroundStyle(.red)
                }
                Spacer(minLength: 12)
                Button {
                    if confirming {
                        pending = true
                        error = false
                        attempt = Task {
                            let ok = await ReaderConfirmation.check("Return to your saved reader", deviceRequired: authenticate)
                            guard !Task.isCancelled else { return }
                            if ok { shelf.switchReader(toGuest: false) }
                            else { error = true; pending = false }
                        }
                    } else { confirming = true }
                } label: {
                    Group {
                        if pending { ProgressView().tint(Color(.systemBackground)) }
                        else { Text(confirming ? "Open Library" : "Continue").bold() }
                    }
                    .frame(maxWidth: .infinity, minHeight: 50)
                    .foregroundStyle(Color(.systemBackground))
                    .background(Color.primary.opacity(selected ? 1 : 0.3), in: Capsule())
                }.buttonStyle(.plain).disabled(!selected || pending)
                    .accessibilityLabel(pending ? "Opening library" : (confirming ? "Open Library" : "Continue"))
                    .accessibilityIdentifier(pending ? "reader-opening" : "reader-confirm")
                Button("Cancel") { dismiss() }.frame(maxWidth: .infinity, minHeight: 42)
            }
            .padding(26)
            .onAppear { authenticate = ReaderConfirmation.requiresDevice }
            .onDisappear { attempt?.cancel() }
        }.presentationDetents([.height(478), .large])
    }
}

struct HiddenBookAccess: View {
    @Environment(\.scenePhase) private var phase
    @Environment(Bookshelf.self) private var shelf
    @State private var approved = false
    @State private var continuing = false
    @State private var busy = false
    @State private var cancelled = false
    @State private var authenticate = false
    @State private var request: Task<Void, Never>?

    var body: some View {
        Group {
            if approved {
                HiddenBooks()
            } else {
                VStack(alignment: .leading, spacing: 17) {
                    Text("Manage hidden books").font(.system(.title, design: .serif, weight: .bold))
                    Text("Hidden titles stay in your local collection. Unhide a book to show it in your library again.")
                        .foregroundStyle(.secondary)
                    if continuing {
                        Label(authenticate ? "Confirm with this device" : "Show titles on this device",
                              systemImage: authenticate ? "lock" : "eye")
                            .font(.headline).accessibilityIdentifier("hidden-confirming")
                        if !authenticate {
                            Text("No device verification is available. Hiding a title only changes how it appears in the library.")
                                .font(.footnote).foregroundStyle(.secondary)
                        }
                    }
                    if cancelled { Text("No titles were shown. Try again when you’re ready.").foregroundStyle(.secondary) }
                    Button {
                        if !continuing { continuing = true; return }
                        busy = true
                        request = Task {
                            let ok = await ReaderConfirmation.check("View your hidden books", deviceRequired: authenticate)
                            guard !Task.isCancelled else { return }
                            busy = false
                            cancelled = !ok
                            approved = ok
                        }
                    } label: {
                        Group {
                            if busy { ProgressView().tint(Color(.systemBackground)) }
                            else { Text(continuing ? "Show Books" : "Continue").bold() }
                        }.frame(maxWidth: .infinity, minHeight: 48)
                            .foregroundStyle(Color(.systemBackground)).background(Color.primary, in: Capsule())
                    }.buttonStyle(.plain).disabled(busy)
                        .accessibilityLabel(busy ? "Opening hidden books" : (continuing ? "Show Books" : "Continue"))
                        .accessibilityIdentifier(busy ? "hidden-opening" : "hidden-confirm")
                    Spacer()
                }.padding(24).navigationTitle("Hidden Books").navigationBarTitleDisplayMode(.inline)
            }
        }
        .onAppear { authenticate = ReaderConfirmation.requiresDevice }
        .onDisappear { request?.cancel() }
        .onChange(of: phase) { _, value in
            if value == .background {
                request?.cancel()
                approved = false
                busy = false
                continuing = false
            }
        }
    }
}
