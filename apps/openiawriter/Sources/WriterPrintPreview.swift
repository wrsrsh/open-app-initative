import PDFKit
import SwiftUI
import UniformTypeIdentifiers

struct WriterPrintPreview: View {
    @EnvironmentObject private var store: WriterStore
    private let file: Manuscript?
    private let url: URL?
    @State private var proof: WriterPublication?
    @State private var index = 0
    @State private var settings = false
    @State private var message = ""
    @State private var saved: URL?
    @State private var exporting = false
    @State private var inspecting = false

    init(file: Manuscript) {
        self.file = file
        url = nil
    }

    init(url: URL) {
        self.url = url
        file = nil
    }

    private var options: WriterPrintOptions { store.library.options.printOptions ?? WriterPrintOptions() }
    private var filename: String { url?.lastPathComponent ?? (file?.stem ?? "Document") + ".pdf" }

    var body: some View {
        VStack(spacing: 0) {
            if let proof {
                pager(proof)
                PDFPageView(document: proof.document, index: index)
                    .accessibilityIdentifier("print.preview")
                actions(proof)
            } else if message.isEmpty {
                ProgressView("Preparing PDF…")
            } else {
                ContentUnavailableView("Couldn’t open PDF", systemImage: "doc.badge.ellipsis",
                                       description: Text(message))
                Button("Try Again") { load() }
            }
        }
        .background(Color(uiColor: .secondarySystemBackground))
        .navigationTitle("PDF").navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if file != nil {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { settings = true } label: { Image(systemName: "slider.horizontal.3") }
                        .accessibilityLabel("Page Setup").accessibilityIdentifier("print.settings")
                }
            }
        }
        .task { if proof == nil { load() } }
        .sheet(isPresented: $settings) {
            PageSetup(template: store.library.options.template, options: options) { template, options in
                if store.edit({ book in
                    book.options.template = template
                    book.options.printOptions = options
                }) {
                    settings = false
                    load()
                }
            }
        }
        .sheet(isPresented: $inspecting) {
            NavigationStack {
                List {
                    if let proof {
                        Section("Destinations") {
                            ForEach(proof.destinations, id: \.self) { url in
                                Text(verbatim: url.absoluteString).font(.callout)
                                    .foregroundStyle(Color.accentColor).textSelection(.enabled)
                            }
                        }
                    }
                }
                .navigationTitle("PDF Links").navigationBarTitleDisplayMode(.inline)
                .toolbar { Button("Done") { inspecting = false }.accessibilityIdentifier("print.linksDone") }
            }.presentationDetents([.medium, .large])
        }
        .fileExporter(isPresented: $exporting, document: proof.map { ExportFile($0.bytes) },
                      contentType: .pdf, defaultFilename: filename) { result in
            do { message = "Saved " + (try result.get().lastPathComponent) }
            catch CocoaError.userCancelled {}
            catch { message = error.localizedDescription }
        }
    }

    private func pager(_ proof: WriterPublication) -> some View {
        HStack {
            Button { index -= 1 } label: { Image(systemName: "chevron.left").frame(width: 44, height: 40) }
                .disabled(index == 0).accessibilityLabel("Previous Page").accessibilityIdentifier("print.previous")
            Spacer()
            Text("Page \(index + 1) of \(proof.document.pageCount)").font(.subheadline.monospacedDigit())
                .accessibilityIdentifier("print.page")
            if let count = proof.imageCount, count > 0 {
                Text(count == 1 ? "1 image" : "\(count) images")
                    .font(.caption).foregroundStyle(.secondary)
                    .accessibilityIdentifier("print.images")
            }
            Spacer()
            Button { index += 1 } label: { Image(systemName: "chevron.right").frame(width: 44, height: 40) }
                .disabled(index + 1 >= proof.document.pageCount)
                .accessibilityLabel("Next Page").accessibilityIdentifier("print.next")
        }
        .padding(.horizontal, 13)
    }

    private func actions(_ proof: WriterPublication) -> some View {
        VStack(spacing: 10) {
            if !message.isEmpty {
                Text(message).font(.footnote).foregroundStyle(.secondary).accessibilityIdentifier("print.result")
            }
            HStack(spacing: 15) {
                if let link = saved ?? url {
                    ShareLink(item: link) { Image(systemName: "square.and.arrow.up") }
                        .accessibilityLabel("Share PDF").accessibilityIdentifier("print.share")
                }
                if let file, let exchange = store.exchange {
                    Button("Save Copy") {
                        do {
                            let output = try exchange.savePDF(name: file.name, data: proof.bytes)
                            saved = output
                            message = "Saved " + output.lastPathComponent
                        } catch { message = error.localizedDescription }
                    }.accessibilityIdentifier("print.save")
                }
                Spacer(minLength: 0)
                if !proof.destinations.isEmpty {
                    Button(proof.destinations.count == 1 ? "1 Link" : "\(proof.destinations.count) Links") { inspecting = true }
                        .accessibilityIdentifier("print.links")
                }
                Button { exporting = true } label: { Image(systemName: "folder.badge.plus") }
                    .accessibilityLabel("Save to Files").accessibilityIdentifier("print.files")
            }.font(.subheadline.weight(.medium)).frame(minHeight: 39)
        }
        .padding(.horizontal, 20).padding(.vertical, 9).background(.bar)
    }

    private func load() {
        do {
            if let file {
                proof = try WriterPublication.make(file, template: store.library.options.template,
                                                   settings: options, images: store.images)
            } else if let url {
                let properties = try url.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey])
                guard properties.isRegularFile == true && properties.isSymbolicLink != true else {
                    throw WriterExchange.Issue.unavailable
                }
                proof = try WriterPublication(bytes: Data(contentsOf: url))
            }
            message = ""
            index = 0
            saved = nil
        } catch {
            proof = nil
            message = error.localizedDescription
        }
    }
}

private struct PDFPageView: UIViewRepresentable {
    let document: PDFDocument
    let index: Int

    func makeUIView(context: Context) -> PDFView {
        let view = PDFView()
        view.displayMode = .singlePage
        view.backgroundColor = .secondarySystemBackground
        view.autoScales = true
        return view
    }

    func updateUIView(_ view: PDFView, context: Context) {
        if view.document !== document {
            view.document = document
            view.autoScales = true
        }
        if let page = document.page(at: index), view.currentPage !== page { view.go(to: page) }
    }
}

private struct PageSetup: View {
    @Environment(\.dismiss) private var dismiss
    @State var template: WriterTemplate
    @State var options: WriterPrintOptions
    var apply: (WriterTemplate, WriterPrintOptions) -> Void

    var body: some View {
        NavigationStack {
            Form {
                Section("Template") {
                    Picker("Template", selection: $template) {
                        ForEach(WriterTemplate.allCases, id: \.self) { item in Text(item.rawValue).tag(item) }
                    }.pickerStyle(.segmented)
                }
                Section("Paper Size") {
                    Picker("Paper Size", selection: $options.paper) {
                        ForEach(WriterPrintOptions.Paper.allCases, id: \.self) { item in Text(item.rawValue).tag(item) }
                    }.pickerStyle(.segmented)
                }
                Section("Headings") {
                    Toggle("Center Headings", isOn: $options.centerHeadings).accessibilityIdentifier("print.center")
                    Toggle("Number Headings", isOn: $options.numberHeadings).accessibilityIdentifier("print.numbers")
                }
                Section("Printing & PDF Export") {
                    Toggle("Title Page", isOn: $options.titlePage).accessibilityIdentifier("print.titlePage")
                    Toggle("Header", isOn: $options.header).accessibilityIdentifier("print.header")
                    Toggle("Page Numbers", isOn: $options.pageNumbers).accessibilityIdentifier("print.footer")
                }
            }
            .navigationTitle("Page Setup").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Apply") { apply(template, options) }.accessibilityIdentifier("print.apply")
                }
            }
        }
    }
}
