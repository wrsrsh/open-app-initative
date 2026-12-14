import SwiftUI

struct CaptureDraftList: View {
    @EnvironmentObject private var store: GraphStore
    @Environment(\.dismiss) private var dismiss
    let graphID: UUID
    @State private var failure = false

    private var graph: NoteGraph? {
        store.library.graphs.first { $0.id == graphID }
    }

    var body: some View {
        NavigationStack {
            List {
                if let graph {
                    let drafts = graph.savedCaptureDrafts
                    Section {
                        ForEach(drafts) { item in
                            if let target = item.target {
                                Button {
                                    change { $0.resumeCapture(item.id) }
                                } label: {
                                    HStack(spacing: 14) {
                                        description(item)
                                        Spacer()
                                        if item.active {
                                            Image(systemName: "checkmark").foregroundStyle(RoamPalette.link)
                                        }
                                    }
                                    .contentShape(Rectangle())
                                }
                                .accessibilityLabel(item.title + ", " + item.text)
                                .accessibilityAddTraits(item.active ? .isSelected : [])
                                .accessibilityIdentifier("draft.resume." + key(target, title: item.title))
                            } else {
                                VStack(alignment: .leading, spacing: 9) {
                                    description(item)
                                    if graph.drafts["today", default: ""].isEmpty {
                                        Button("Move draft to Today") {
                                            change { $0.resumeCapture(item.id, recoverToToday: true) }
                                        }
                                        .accessibilityIdentifier("draft.recover." + item.id)
                                    } else if item.id.hasPrefix("recovered.") {
                                        Text("Swap drafts to open this note. Today’s text will stay here for later.")
                                            .font(.footnote).foregroundStyle(.secondary)
                                        Button("Swap with Today") {
                                            change { $0.exchangeWithToday(item.id) }
                                        }
                                        .buttonStyle(.borderless)
                                        .accessibilityLabel("Swap with Today")
                                        .accessibilityValue(item.text)
                                        .accessibilityIdentifier("draft.swap." + item.id)
                                    } else {
                                        Text("Send or clear the draft in Today to recover this text there.")
                                            .font(.footnote).foregroundStyle(.secondary)
                                    }
                                }
                            }
                        }
                    } header: {
                        Text(graph.name)
                    } footer: {
                        Text("Opening another draft keeps the current text on its own page.")
                    }
                    Section("Start a separate draft") {
                        destination(.today, title: "Today", graph: graph)
                        if let date = Calendar.current.date(byAdding: .day, value: 1, to: Date()) {
                            destination(.day(Calendar.current.startOfDay(for: date)), title: "Tomorrow", graph: graph)
                        }
                        ForEach(graph.available.filter { $0.daily == nil }.sorted { $0.title < $1.title }) { page in
                            destination(.page(page.id), title: page.title, graph: graph)
                        }
                    }
                } else {
                    Text("This graph is no longer available.")
                }
            }
            .navigationTitle("Capture drafts").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }.accessibilityIdentifier("draft.done")
                }
            }
            .alert("Draft unavailable", isPresented: $failure) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("The graph changed. Your draft is still saved on its original page.")
            }
        }
    }

    private func description(_ item: CaptureDraft) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(item.title).font(.headline).foregroundStyle(RoamPalette.ink)
            Text(item.text).font(.subheadline).foregroundStyle(.secondary)
                .multilineTextAlignment(.leading).lineLimit(3)
        }.padding(.vertical, 4)
    }

    @ViewBuilder private func destination(_ target: CaptureDestination, title: String, graph: NoteGraph) -> some View {
        if graph.drafts[target.key, default: ""].isEmpty {
            Button {
                change { $0.selectCapture(target, carryDraft: false) }
            } label: {
                Label(title, systemImage: "plus.circle")
                    .frame(maxWidth: .infinity, minHeight: 36, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .accessibilityIdentifier("draft.new." + key(target, title: title))
        }
    }

    private func key(_ target: CaptureDestination, title: String) -> String {
        switch target {
        case .today: "today"
        case .day: "day." + title
        case .page: "page." + title
        }
    }

    private func change(_ edit: (inout NoteGraph) -> Bool) {
        var switched = false
        let saved = store.commit { library in
            library.mutate(graphID) { switched = edit(&$0) }
        }
        if saved && switched { dismiss() }
        else { failure = true }
    }
}
