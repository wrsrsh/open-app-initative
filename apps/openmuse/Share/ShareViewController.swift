import SwiftUI
import UniformTypeIdentifiers
import UIKit

@MainActor
final class ShareViewController: UIViewController {
    override func viewDidLoad() {
        super.viewDidLoad()
        let input = extensionContext?.inputItems.compactMap { $0 as? NSExtensionItem } ?? []
        let providers = input.flatMap { $0.attachments ?? [] }
        let text = input.compactMap { $0.attributedContentText?.string }.joined(separator:"\n")
        let composer = ShareComposer(providers:providers,initialText:text) { [weak self] sent in
            if sent { self?.extensionContext?.completeRequest(returningItems:nil) }
            else { self?.extensionContext?.cancelRequest(withError:CocoaError(.userCancelled)) }
        }
        let controller = UIHostingController(rootView:composer)
        addChild(controller)
        view.addSubview(controller.view)
        controller.view.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            controller.view.topAnchor.constraint(equalTo:view.topAnchor),
            controller.view.bottomAnchor.constraint(equalTo:view.bottomAnchor),
            controller.view.leftAnchor.constraint(equalTo:view.leftAnchor),
            controller.view.rightAnchor.constraint(equalTo:view.rightAnchor)
        ])
        controller.didMove(toParent:self)
    }
}

private struct ShareComposer: View {
    let providers: [NSItemProvider]
    let initialText: String
    let finish: (Bool) -> Void
    @State private var note = ""
    @State private var sending = false
    @State private var failure: String?
    @State private var sentIndices: Set<Int> = []

    var body: some View {
        NavigationStack {
            Form {
                Section("Outbox") {
                    ForEach(providers.indices,id:\.self) { index in
                        let provider = providers[index]
                        let type = preferredType(provider)
                        Label(provider.suggestedName ?? type.localizedDescription ?? "Item",
                              systemImage:sentIndices.contains(index) ? "checkmark.circle.fill" : icon(type))
                            .lineLimit(2)
                    }
                    if providers.isEmpty && !initialText.isEmpty { Text(initialText).lineLimit(5) }
                }
                Section {
                    TextField("Add a thought",text:$note,axis:.vertical).lineLimit(2...6)
                }
                if let failure { Text(failure).foregroundStyle(.red) }
                Button {
                    Task { await send() }
                } label: {
                    HStack {
                        Spacer()
                        if sending { ProgressView() } else { Text("Send to OpenMuse").bold() }
                        Spacer()
                    }
                }.disabled(sending || (providers.isEmpty && initialText.isEmpty && note.isEmpty))
            }
            .navigationTitle("OpenMuse").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement:.cancellationAction) { Button("Cancel") { finish(false) }.disabled(sending) }
            }
        }
        .tint(Color(red:0.45,green:0.24,blue:0.79))
        .interactiveDismissDisabled(sending)
    }

    private func icon(_ type: UTType) -> String {
        if type.conforms(to:.image) { return "photo" }
        if type.conforms(to:.url) { return "link" }
        if type.conforms(to:.audio) { return "waveform" }
        return "doc.text"
    }

    private func preferredType(_ provider: NSItemProvider) -> UTType {
        let types = provider.registeredTypeIdentifiers.compactMap { UTType($0) }
        for kind: UTType in [.image,.pdf,.audio,.fileURL,.url,.plainText,.data] {
            if let match = types.first(where: { $0.conforms(to:kind) }) { return match }
        }
        return types.first ?? .data
    }

    @MainActor private func send() async {
        guard let queue = MuseShareQueue.shared else { failure = "The shared Outbox is unavailable."; return }
        sending = true
        failure = nil
        defer { sending = false }
        do {
            for index in providers.indices where !sentIndices.contains(index) {
                let provider = providers[index]
                let type = preferredType(provider)
                let delivery = try await load(provider,type:type)
                try queue.enqueue(delivery)
                sentIndices.insert(index)
            }
            let caption = [providers.isEmpty ? initialText : "",note]
                .filter { !$0.isEmpty }.joined(separator:"\n").trimmingCharacters(in:.whitespacesAndNewlines)
            if !caption.isEmpty {
                try queue.enqueue(MuseDelivery(kind:.text,name:String(caption.prefix(75)),text:caption))
            }
            finish(true)
        } catch { failure = "Couldn’t save this item. \(error.localizedDescription)" }
    }

    private func load(_ provider: NSItemProvider, type: UTType) async throws -> MuseDelivery {
        let name = provider.suggestedName ?? type.localizedDescription ?? "Shared file"
        if type.conforms(to:.url) || type.conforms(to:.plainText) {
            let item = try await provider.loadItem(forTypeIdentifier:type.identifier,options:nil)
            if let url = item as? URL {
                if url.isFileURL {
                    let fileType = UTType(filenameExtension:url.pathExtension) ?? .data
                    return try Self.file(url,name:url.lastPathComponent,type:fileType)
                }
                return MuseDelivery(kind:.link,name:url.host ?? name,text:url.absoluteString,type:UTType.url.identifier)
            }
            let text = (item as? String) ?? (item as? Data).flatMap { String(data:$0,encoding:.utf8) }
            if let text, !text.isEmpty {
                let isWeb = text.hasPrefix("https://") || text.hasPrefix("http://")
                return MuseDelivery(kind:isWeb ? .link : .text,name:String(text.prefix(75)),text:text,type:type.identifier)
            }
        }
        return try await withCheckedThrowingContinuation { continuation in
            provider.loadFileRepresentation(forTypeIdentifier:type.identifier) { url,error in
                guard let url else {
                    continuation.resume(throwing:error ?? CocoaError(.fileReadUnknown))
                    return
                }
                do { continuation.resume(returning:try Self.file(url,name:name,type:type)) }
                catch { continuation.resume(throwing:error) }
            }
        }
    }

    nonisolated private static func file(_ url: URL, name: String, type: UTType) throws -> MuseDelivery {
        let access = url.startAccessingSecurityScopedResource()
        defer { if access { url.stopAccessingSecurityScopedResource() } }
        let size = try url.resourceValues(forKeys:[.fileSizeKey]).fileSize ?? 0
        guard size <= 24_000_000 else { throw CocoaError(.fileReadTooLarge) }
        let kind: MuseDelivery.Kind
        if type.conforms(to:.image) { kind = .image }
        else if type.conforms(to:.pdf) { kind = .pdf }
        else if type.conforms(to:.audio) { kind = .audio }
        else { kind = .file }
        return MuseDelivery(kind:kind,name:name,type:type.identifier,bytes:try Data(contentsOf:url))
    }
}
