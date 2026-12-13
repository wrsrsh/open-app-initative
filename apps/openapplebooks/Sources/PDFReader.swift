import SwiftUI
import PDFKit

struct PDFReader: View {
    @Environment(Bookshelf.self) private var shelf
    @Environment(\.dismiss) private var dismiss
    let book: Book
    @State private var document: PDFDocument?
    @State private var page = 0
    @State private var continuous = true
    @State private var showPages = false
    @State private var showChrome = true

    var body: some View {
        NavigationStack {
            Group {
                if let document {
                    PDFCanvas(document: document, current: $page, continuous: continuous)
                        .onChange(of: page) { _, next in
                            shelf.update(book, position: next, fraction: Double(next) / Double(max(1, document.pageCount - 1)))
                        }
                        .safeAreaInset(edge: .bottom) {
                            if showChrome {
                                HStack {
                                    Button("Pages", systemImage: "square.grid.2x2") { showPages = true }
                                        .labelStyle(.iconOnly)
                                    Slider(value: Binding(get: { Double(page) }, set: { page = Int($0) }),
                                           in: 0...Double(max(1, document.pageCount - 1)), step: 1)
                                        .disabled(document.pageCount <= 1)
                                    Text("\(page + 1)/\(document.pageCount)").font(.caption.monospacedDigit())
                                }.padding(.horizontal).padding(.vertical, 10).glassEffect().padding()
                            }
                        }
                        .sheet(isPresented: $showPages) {
                            PDFIndex(document: document, bookmarks: shelf.state(book).bookmarks) { selected in
                                page = selected
                                showPages = false
                            }
                        }
                } else { ContentUnavailableView("Unable to Display PDF", systemImage: "doc") }
            }
            .navigationTitle(book.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { CloseButton() }
                ToolbarItem(placement: .topBarTrailing) {
                    Button { shelf.bookmark(book, at: page) } label: {
                        Image(systemName: shelf.state(book).bookmarks.contains(page) ? "bookmark.fill" : "bookmark")
                    }.accessibilityLabel("Bookmark")
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Toggle("Vertical Scrolling", isOn: $continuous)
                        Toggle("Show Page Slider", isOn: $showChrome)
                        if let url = book.url { ShareLink(item: url) }
                    } label: { Image(systemName: "ellipsis") }
                }
            }
        }
        .onAppear {
            guard let url = book.url, let pdf = PDFDocument(url: url), pdf.pageCount > 0 else { return }
            page = min(max(0, shelf.state(book).position ?? 0), pdf.pageCount - 1)
            document = pdf
            shelf.activeReadingID = book.id
        }
        .onChange(of: showPages) { _, showing in shelf.activeReadingID = showing ? nil : book.id }
        .onDisappear { if shelf.activeReadingID == book.id { shelf.activeReadingID = nil } }
    }
}

private struct PDFCanvas: UIViewRepresentable {
    let document: PDFDocument
    @Binding var current: Int
    let continuous: Bool

    func makeCoordinator() -> Coordinator { Coordinator(current: $current) }
    func makeUIView(context: Context) -> PDFView {
        let pdf = PDFView()
        pdf.document = document
        pdf.autoScales = true
        NotificationCenter.default.addObserver(context.coordinator, selector: #selector(Coordinator.changed(_:)),
                                               name: .PDFViewPageChanged, object: pdf)
        return pdf
    }
    func updateUIView(_ pdf: PDFView, context: Context) {
        let displayMode: PDFDisplayMode = continuous ? .singlePageContinuous : .singlePage
        if pdf.displayMode != displayMode {
            pdf.displayMode = displayMode
            pdf.displayDirection = .vertical
            pdf.usePageViewController(!continuous)
            pdf.autoScales = true
        }
        if let page = document.page(at: current), pdf.currentPage !== page { pdf.go(to: page) }
    }
    final class Coordinator: NSObject {
        var current: Binding<Int>
        init(current: Binding<Int>) { self.current = current }
        @objc func changed(_ notification: Notification) {
            guard let view = notification.object as? PDFView, let page = view.currentPage, let document = view.document else { return }
            let number = document.index(for: page)
            guard (0..<document.pageCount).contains(number), number != current.wrappedValue else { return }
            DispatchQueue.main.async { [weak self, weak view] in
                if view?.currentPage === page { self?.current.wrappedValue = number }
            }
        }
    }
}

private struct PDFIndex: View {
    let document: PDFDocument
    let bookmarks: [Int]
    let jump: (Int) -> Void
    @State private var query = ""
    @State private var saved = false
    @State private var matches: [Int] = []
    var body: some View {
        NavigationStack {
            ScrollView {
                Picker("Pages", selection: $saved) {
                    Text("All Pages").tag(false)
                    Text("Bookmarks").tag(true)
                }.pickerStyle(.segmented).padding()
                LazyVGrid(columns: [.init(.adaptive(minimum: 90))], spacing: 16) {
                    let indices = saved ? bookmarks : Array(0..<document.pageCount)
                    ForEach(query.isEmpty ? indices : indices.filter { matches.contains($0) }, id: \.self) { index in
                        if let page = document.page(at: index) {
                            Button { jump(index) } label: {
                                VStack {
                                    Image(uiImage: page.thumbnail(of: CGSize(width: 128, height: 175), for: .cropBox))
                                        .resizable().scaledToFit().frame(height: 126).shadow(radius: 3)
                                    Text("\(index + 1)").font(.caption)
                                }
                            }
                        }
                    }
                }.padding(.horizontal)
            }
            .navigationTitle("Pages").navigationBarTitleDisplayMode(.inline)
            .searchable(text: $query, prompt: "Search PDF")
            .onChange(of: query) { _, term in
                matches = term.isEmpty ? [] : document.findString(term, withOptions: .caseInsensitive)
                    .flatMap(\.pages).map { document.index(for: $0) }
            }
            .toolbar { ToolbarItem(placement: .topBarTrailing) { CloseButton() } }
        }
    }
}
