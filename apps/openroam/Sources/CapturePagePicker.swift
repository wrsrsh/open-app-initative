import SwiftUI

/// The picker owns the whole choice, including the date view and the
/// existing-draft prompt. Its lifetime is independent of the live timestamp.
struct CapturePagePicker: View {
    @EnvironmentObject private var store: GraphStore
    @Environment(\.dismiss) private var dismiss
    let graph: NoteGraph
    @State private var query = ""
    @State private var calendar = false
    @State private var selected = Date()
    @State private var conflict: CaptureDestination?
    @State private var unavailable = false

    var body: some View {
        NavigationStack {
            Group {
                if calendar { dates }
                else { destinations }
            }
            .navigationTitle(calendar ? "Daily Note" : "Capture destination")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }.accessibilityIdentifier("capture.cancelDestination")
                }
                if calendar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Choose") { choose(.day(Calendar.current.startOfDay(for: selected))) }
                            .accessibilityIdentifier("capture.choose")
                    }
                }
            }
            .alert("Another draft is saved here", isPresented: Binding(
                get: { conflict != nil }, set: { if !$0 { conflict = nil } }
            ), presenting: conflict) { target in
                Button("Stay Here", role: .cancel) { dismiss() }
                Button("Open Saved Draft") { choose(target, carry: false) }
            } message: { _ in
                Text("Your current draft will stay on its original page.")
            }
            .alert("Destination unavailable", isPresented: $unavailable) {
                Button("OK") { dismiss() }
            } message: {
                Text("Your draft is still saved. Choose another page.")
            }
        }
    }

    private var destinations: some View {
        let pages = graph.capturePages(matching: query)
        return List {
            Section {
                TextField("Find a page", text: $query)
                    .textInputAutocapitalization(.never).autocorrectionDisabled()
                    .accessibilityIdentifier("capture.filterPages")
            }
            if query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                Section("Daily notes") {
                    row(.today, "Today", icon: "calendar", id: "capture.today")
                    row(.day(offset(1)), "Tomorrow", icon: "sunrise", id: "capture.tomorrow")
                    Button {
                        if case .day(let day) = graph.captureTarget { selected = day }
                        calendar = true
                    } label: {
                        Label("Choose Date…", systemImage: "calendar.badge.plus")
                            .frame(maxWidth: .infinity, minHeight: 36, alignment: .leading)
                            .contentShape(Rectangle())
                    }
                    .accessibilityIdentifier("capture.calendar")
                }
            }
            Section("Pages") {
                if pages.isEmpty { Text("No matching pages").foregroundStyle(.secondary) }
                ForEach(pages) { page in
                    row(.page(page.id), page.title, icon: "doc.text", id: "capture.destination." + page.title)
                }
            }
        }
        .scrollDismissesKeyboard(.interactively)
    }

    private func row(_ target: CaptureDestination, _ name: String, icon: String, id: String) -> some View {
        let saved = graph.hasDraft(at: target)
        let current = graph.captureTarget == target
        return Button { choose(target) } label: {
            HStack(spacing: 12) {
                Image(systemName: icon).frame(width: 22).foregroundStyle(RoamPalette.icon)
                Text(name).foregroundStyle(RoamPalette.ink).multilineTextAlignment(.leading)
                Spacer(minLength: 4)
                if saved {
                    Text("Draft").font(.caption.weight(.medium)).foregroundStyle(RoamPalette.muted)
                        .padding(.horizontal, 8).padding(.vertical, 4)
                        .background(RoamPalette.surface, in: Capsule())
                }
                if current { Image(systemName: "checkmark").foregroundStyle(RoamPalette.link) }
            }
            .frame(maxWidth: .infinity, minHeight: 36, alignment: .leading)
            .contentShape(Rectangle())
        }
        .accessibilityLabel(name)
        .accessibilityIdentifier(id)
        .accessibilityAddTraits(current ? .isSelected : [])
        .accessibilityValue(saved ? "Draft saved" : "")
    }

    private var dates: some View {
        List {
            DatePicker("Daily note", selection: $selected, displayedComponents: .date)
                .datePickerStyle(.graphical)
            Button("Yesterday") { selected = offset(-1) }
            Button("Today") { selected = Date() }
            Button("Tomorrow") { selected = offset(1) }.accessibilityIdentifier("capture.nextDay")
        }
    }

    private func offset(_ days: Int) -> Date {
        let day = Calendar.current.startOfDay(for: Date())
        return Calendar.current.date(byAdding: .day, value: days, to: day) ?? day
    }

    private func choose(_ target: CaptureDestination, carry: Bool = true) {
        var switched = false
        var occupied = false
        let saved = store.commit { library in
            library.mutate(graph.id) { current in
                guard current.captureTarget == graph.captureTarget else { return }
                if case .page(let id) = target, current.available.allSatisfy({ $0.id != id }) { return }
                switched = current.selectCapture(target, carryDraft: carry)
                occupied = !switched && carry && current.hasDraft(at: target)
            }
        }
        if !saved || switched { dismiss() }
        else if occupied { conflict = target }
        else { unavailable = true }
    }
}
