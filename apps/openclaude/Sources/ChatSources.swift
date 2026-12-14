import SwiftUI
import UIKit

struct ChatSources: View {
    @EnvironmentObject private var desk: ChatDesk
    @Environment(\.dismiss) private var dismiss
    let messageID: UUID

    var body: some View {
        NavigationStack {
            ScrollView {
                if let thread = desk.book.active,
                   let message = thread.messages.first(where: { $0.id == messageID }),
                   let links = message.references, !links.isEmpty {
                    LazyVStack(alignment: .leading, spacing: 13) {
                        Text("Passages from files attached in this conversation.")
                            .font(.subheadline).foregroundStyle(Clay.quiet)
                        ForEach(Array(links.enumerated()), id: \.offset) { i, ref in
                            if let file = thread.attachment(for: ref), let quote = ref.excerpt(in: file) {
                                NavigationLink {
                                    SourcePage(file: file, reference: ref)
                                } label: {
                                    VStack(alignment: .leading, spacing: 14) {
                                        HStack(spacing: 11) {
                                            Text("\(i + 1)").font(.footnote.weight(.semibold))
                                                .frame(width: 29, height: 29).background(Clay.bubble, in: Circle())
                                            VStack(alignment: .leading, spacing: 3) {
                                                Text(verbatim: file.name).font(.body.weight(.medium)).lineLimit(2)
                                                    .truncationMode(.middle)
                                                Text("Line \(ref.line)").font(.footnote).foregroundStyle(Clay.quiet)
                                            }
                                            Spacer()
                                            Image(systemName: "chevron.right").font(.footnote).foregroundStyle(Clay.quiet)
                                        }
                                        Text(verbatim: quote).font(.system(size: 17, design: .serif))
                                            .lineSpacing(4).multilineTextAlignment(.leading).lineLimit(7)
                                    }
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .padding(15).background(Clay.card, in: .rect(cornerRadius: 16))
                                }
                                .accessibilityLabel("\(file.name), line \(ref.line), \(quote)")
                                .accessibilityIdentifier("sources.open.\(i + 1)")
                            } else {
                                Label("This source is unavailable", systemImage: "doc.badge.ellipsis")
                                    .foregroundStyle(Clay.quiet)
                            }
                        }
                    }.padding(18)
                } else {
                    ContentUnavailableView("No source available", systemImage: "doc.text.magnifyingglass")
                }
            }
            .foregroundStyle(Clay.ink).background(Clay.paper)
            .navigationTitle("Sources").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) {
                Button("Done") { dismiss() }.accessibilityIdentifier("sources.close")
            } }
        }
    }
}

private struct SourcePage: View {
    @Environment(\.dismiss) private var dismiss
    let file: ChatAttachment
    let reference: ChatReference
    @State private var position = 0
    @State private var copied = false

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Button {
                    position += 1
                } label: { Label("Line \(reference.line)", systemImage: "scope") }
                    .accessibilityIdentifier("sources.locate")
                Spacer()
                Button {
                    if let text = reference.excerpt(in: file) {
                        UIPasteboard.general.string = text
                        copied = true
                    }
                } label: {
                    Label(copied ? "Copied" : "Copy passage", systemImage: copied ? "checkmark" : "doc.on.doc")
                }.accessibilityIdentifier("sources.copy")
            }
            .font(.subheadline.weight(.medium)).foregroundStyle(Clay.coral)
            .padding(.horizontal, 17).frame(minHeight: 52)
            Divider()
            SourceText(file: file, reference: reference, location: position)
        }
        .background(Clay.paper).navigationTitle(file.name).navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .confirmationAction) {
            Button("Sources") { dismiss() }.accessibilityIdentifier("sources.back")
        } }
    }
}

private struct SourceText: UIViewRepresentable {
    let file: ChatAttachment
    let reference: ChatReference
    let location: Int

    final class Coordinator {
        var generation = -1
        var sourceID: String?
        var size: UIContentSizeCategory?
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> UITextView {
        let view = UITextView()
        view.backgroundColor = .clear
        view.isEditable = false
        view.isSelectable = true
        view.dataDetectorTypes = []
        view.textContainerInset = UIEdgeInsets(top: 21, left: 16, bottom: 40, right: 16)
        view.accessibilityIdentifier = "sources.original"
        return view
    }

    func updateUIView(_ view: UITextView, context: Context) {
        guard reference.excerpt(in: file) != nil else { return }
        let state = context.coordinator
        let range = NSRange(location: reference.location, length: reference.length)
        if state.sourceID != reference.id || state.size != view.traitCollection.preferredContentSizeCategory {
            let style = NSMutableParagraphStyle()
            style.lineSpacing = 5
            let attr = NSMutableAttributedString(string: file.body, attributes: [
                .font: UIFont.preferredFont(forTextStyle: .body),
                .foregroundColor: UIColor.label, .paragraphStyle: style
            ])
            attr.addAttribute(.backgroundColor, value: UIColor.systemOrange.withAlphaComponent(0.27), range: range)
            view.attributedText = attr
            state.sourceID = reference.id
            state.size = view.traitCollection.preferredContentSizeCategory
            state.generation = -1
        }
        guard state.generation != location else { return }
        state.generation = location
        DispatchQueue.main.async { [weak view] in
            view?.scrollRangeToVisible(range)
        }
    }
}
