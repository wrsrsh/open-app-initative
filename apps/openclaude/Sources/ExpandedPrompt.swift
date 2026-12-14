import SwiftUI

extension ChatDraft {
    var textSelection: TextSelection? {
        guard selection != nil else { return nil }
        let range = selectedText
        return range.isEmpty ? TextSelection(insertionPoint: range.lowerBound) : TextSelection(range: range)
    }
}

extension ChatDesk {
    /// Capture the originating thread in every callback, including changes
    /// queued by the keyboard just before a switch to history or another chat.
    func promptText(_ id: UUID) -> Binding<String> {
        Binding(get: {
            guard self.book.selected == id else { return "" }
            return self.book.active?.draft.text ?? ""
        }, set: { text in
            guard self.book.selected == id, self.book.active?.archived == false else { return }
            self.edit({ $0.draft.text = text }, immediate: false)
        })
    }

    func remember(_ selection: TextSelection?, for id: UUID) {
        guard let thread = book.active, thread.id == id, !thread.archived,
              case let .selection(range)? = selection?.indices else { return }
        let text = thread.draft.text
        guard range.lowerBound.samePosition(in: text.utf16) != nil,
              range.upperBound.samePosition(in: text.utf16) != nil else { return }
        let span = NSRange(range, in: text)
        guard span != thread.draft.selection else { return }
        edit({ _ = $0.draft.remember(span, in: text) }, immediate: false)
    }
}

struct ExpandedPrompt: View {
    let threadID: UUID
    @EnvironmentObject private var desk: ChatDesk
    @Environment(\.dismiss) private var dismiss
    @State private var cursor: TextSelection?
    @FocusState private var typing: Bool

    var body: some View {
        NavigationStack {
            Group {
                if let thread = desk.book.active, thread.id == threadID {
                    editor(thread)
                } else {
                    ContentUnavailableView("Draft unavailable", systemImage: "bubble.left")
                }
            }
            .navigationTitle("Edit prompt")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        typing = false
                        desk.flush()
                        dismiss()
                    }.accessibilityIdentifier("prompt.done")
                }
            }
        }
        .onDisappear { desk.flush() }
    }

    private func editor(_ thread: ChatThread) -> some View {
        let draft = thread.draft
        let selected = String(draft.text[draft.selectedText])
        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label(thread.engine.rawValue, systemImage: "bubble.left")
                Spacer()
                if thread.temporary {
                    Label("Temporary", systemImage: "theatermasks")
                } else if !draft.files.isEmpty {
                    Label("\(draft.files.count)", systemImage: "paperclip")
                }
            }.foregroundStyle(Clay.quiet).font(.subheadline).padding(.horizontal, 19)
            TextEditor(text: desk.promptText(threadID), selection: $cursor)
                .scrollContentBackground(.hidden)
                .padding(.horizontal, 15)
                .font(.system(size: 18)).lineSpacing(4)
                .focused($typing).autocorrectionDisabled()
                .accessibilityIdentifier("prompt.editor")
                .onAppear { cursor = draft.textSelection }
                .onChange(of: cursor) { _, next in
                    if typing { desk.remember(next, for: threadID) }
                }
            Divider()
            HStack(spacing: 18) {
                Button {
                    change { _ = $0.selectParagraph() }
                } label: {
                    Image(systemName: "paragraphsign").frame(width: 36, height: 38)
                }
                .disabled(draft.text.isEmpty)
                .accessibilityLabel("Select paragraph").accessibilityIdentifier("prompt.paragraph")
                Button {
                    change { $0.quoteSelection() }
                } label: {
                    Image(systemName: "text.quote").frame(width: 36, height: 38)
                }
                .disabled(selected.isEmpty)
                .accessibilityLabel("Quote selection").accessibilityIdentifier("prompt.quote")
                Spacer()
                Text(selected.isEmpty ? "\(draft.text.count) characters" : "\(selected.count) selected")
                    .font(.caption).monospacedDigit().foregroundStyle(Clay.quiet)
                    .accessibilityIdentifier("prompt.counter")
                if typing {
                    Button { typing = false } label: {
                        Image(systemName: "keyboard.chevron.compact.down").frame(width: 36, height: 38)
                    }
                    .accessibilityLabel("Hide keyboard")
                }
            }.font(.system(size: 17, weight: .medium)).padding(.horizontal, 15).padding(.bottom, 6)
        }
        .padding(.top, 8)
        .foregroundStyle(Clay.ink)
        .background(Clay.paper.ignoresSafeArea())
    }

    private func change(_ operation: (inout ChatDraft) -> Void) {
        guard var draft = desk.book.active?.draft, desk.book.selected == threadID else { return }
        operation(&draft)
        desk.edit { $0.draft = draft }
        cursor = draft.textSelection
    }
}
