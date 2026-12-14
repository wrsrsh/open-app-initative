import SwiftUI

/// The bundled observation booklet uses the same page reference model as
/// an imported PDF. Keeping a page leaves the original article in place.
struct FieldReader: View {
    let library: MuseLibrary
    let card: MuseCard
    @State private var page: Int
    @State private var zoom: CGFloat = 1
    @GestureState private var pinch: CGFloat = 1

    init(library: MuseLibrary, card: MuseCard) {
        self.library = library
        self.card = card
        _page = State(initialValue: min(1, max(0, card.page ?? 0)))
    }

    private func scale(_ proposed: CGFloat) -> CGFloat {
        max(1, min(5, proposed.isFinite ? proposed : 1))
    }

    var body: some View {
        VStack(spacing: 10) {
            GeometryReader { geo in
                let base = max(1, min(geo.size.width - 24, (geo.size.height - 24) * 500 / 645))
                let width = base * scale(zoom * pinch)
                ScrollView([.horizontal, .vertical]) {
                    FieldPaper(page: page)
                        .frame(width: width, height: width * 645 / 500)
                        .shadow(color: .black.opacity(0.15), radius: 4, y: 2)
                        .padding(12)
                        .frame(minWidth: geo.size.width, minHeight: geo.size.height)
                        .contentShape(Rectangle())
                        .onTapGesture(count: 2) { zoom = zoom > 1 ? 1 : 2 }
                        .accessibilityIdentifier("article-paper")
                }
                .id(page)
                .simultaneousGesture(MagnifyGesture().updating($pinch) { value, state, _ in
                    state = value.magnification
                }.onEnded { value in zoom = scale(zoom * value.magnification) })
                .background(Color.museCanvas(library.workspace.dark))
            }
            HStack(spacing: 5) {
                direction(-1)
                Text(verbatim: "\(page + 1) of 2").font(.subheadline.monospacedDigit())
                    .accessibilityIdentifier("article-page")
                direction(1)
                Spacer(minLength: 1)
                Button { zoom = zoom == 1 ? 2 : 1 } label: {
                    Image(systemName: zoom == 1 ? "plus.magnifyingglass" : "arrow.down.right.and.arrow.up.left")
                        .frame(width: 37, height: 43).contentShape(Rectangle())
                }
                .accessibilityIdentifier("article-zoom")
                .accessibilityLabel(zoom == 1 ? "Zoom in" : "Fit page")
                .accessibilityValue(String(Int((zoom * 100).rounded())) + "%")
                Button("Keep page") { keepPage() }
                    .buttonStyle(.borderedProminent).accessibilityIdentifier("article-keep")
            }
            .padding(.horizontal, 13)
        }
    }

    private func direction(_ step: Int) -> some View {
        Button {
            zoom = 1
            page = min(1, max(0, page + step))
        } label: {
            Image(systemName: step < 0 ? "chevron.left" : "chevron.right")
                .frame(width: 36, height: 43).contentShape(Rectangle())
        }
        .disabled(!(0...1).contains(page + step))
        .accessibilityLabel(step < 0 ? "Previous page" : "Next page")
        .accessibilityIdentifier(step < 0 ? "article-prev" : "article-next")
    }

    private func keepPage() {
        guard var reference = library.workspace.excerpt(of: card.id, page: page, count: 2) else { return }
        if library.page == .outbox { reference.capturedAt = Date() }
        library.add(reference)
    }
}
