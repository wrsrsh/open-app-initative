import SwiftUI

struct ToolsPanel: View {
    @EnvironmentObject private var desk: ChatDesk
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section("Try a local tool") {
                    action("Summarize text", "text.alignleft", "Summarize the key points:\n")
                    action("Find action items", "checklist", "Find action items in the notes:\n")
                    action("Make study cards", "rectangle.on.rectangle", "Make flashcards:\n")
                    action("Analyze a CSV", "tablecells", "Analyze this CSV:\n")
                    action("Draft an email", "envelope", "Draft an email about ")
                    action("Calculate", "function", "Calculate ")
                }
                Section {
                    Label("Email, calendar and cloud drives", systemImage: "network.slash")
                    Text("This offline workspace has no connected accounts. You can review an answer and share a copy using the iOS share sheet.")
                        .font(.subheadline).foregroundStyle(.secondary)
                } header: { Text("Unavailable integrations") }
            }.navigationTitle("Tools").navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Close") { dismiss() }.accessibilityIdentifier("tools.close") }
        }
    }

    private func action(_ title: String, _ image: String, _ prompt: String) -> some View {
        Button(title, systemImage: image) {
            desk.edit { $0.draft.text = prompt + $0.draft.text }
            dismiss()
        }
    }
}

struct ProposalPanel: View {
    @Environment(\.dismiss) private var dismiss
    let text: String

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 17) {
                Label("Share a copy", systemImage: "square.and.arrow.up").font(.title2.weight(.semibold))
                Text("Only this response will be included. You’ll choose where it goes in the share sheet.")
                    .font(.subheadline).foregroundStyle(.secondary)
                ScrollView {
                    Text(verbatim: text).textSelection(.enabled).frame(maxWidth: .infinity, alignment: .leading).padding()
                }.background(Clay.bubble, in: RoundedRectangle(cornerRadius: 14))
                ShareLink(item: text) {
                    Label("Continue to share sheet", systemImage: "square.and.arrow.up")
                        .frame(maxWidth: .infinity, minHeight: 50)
                        .foregroundStyle(Clay.paper).background(Clay.inverted, in: Capsule())
                }
            }.padding(20)
            .navigationTitle("Review action").navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Cancel") { dismiss() }.accessibilityIdentifier("share.cancel") }
        }.presentationDetents([.medium, .large])
    }
}

struct LinkPanel: View {
    @Environment(\.dismiss) private var dismiss
    let url: URL
    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 13) {
                Text(url.host ?? "Web address").font(.headline)
                Text(verbatim: url.absoluteString).textSelection(.enabled).foregroundStyle(.secondary)
                Text("You can copy this link to a browser to read it.").font(.footnote).foregroundStyle(.secondary)
                Button("Copy link", systemImage: "doc.on.doc") {
                    UIPasteboard.general.string = url.absoluteString
                    dismiss()
                }.buttonStyle(.bordered)
                Spacer()
            }.frame(maxWidth: .infinity, alignment: .leading).padding(20)
            .navigationTitle("Website").navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Close") { dismiss() }.accessibilityIdentifier("link.close") }
        }.presentationDetents([.medium, .large])
    }
}
