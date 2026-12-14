import SwiftUI

/// Editorial selections leave room for the cover, our note and the reader’s
/// own rating. The text and cover share one target, with a separate action.
struct DebutSelection: View {
    @Environment(Bookshelf.self) private var shelf
    let book: Book
    let guide: String

    var body: some View {
        VStack(alignment: .leading, spacing: 21) {
            NavigationLink(value: Destination.details(book)) {
                HStack(alignment: .top, spacing: 21) {
                    Cover(book: book, width: 88)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(book.title).font(.subheadline.bold())
                        Text(book.author).font(.subheadline).foregroundStyle(.secondary)
                        credits
                    }
                    Spacer(minLength: 0)
                }
                .multilineTextAlignment(.leading).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("row." + book.id)
            .overlay(alignment: .bottomLeading) {
                getBook.padding(.leading, 109)
            }
            .contextMenu { BookMenu(book: book) }
            HStack(alignment: .top, spacing: 6) {
                Image(systemName: "quote.opening")
                    .font(.headline.bold()).foregroundStyle(.tertiary).accessibilityHidden(true)
                Text(guide)
                    .font(.system(.title3, design: .serif))
                    .lineSpacing(2)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("firsts.note." + book.id)
            }
            .padding(.horizontal, 14).padding(.vertical, 20)
            .background(Color(.secondarySystemBackground), in: .rect(cornerRadius: 15))
        }
        .padding(.horizontal, 30).padding(.top, 21).padding(.bottom, 18)
    }

    private var credits: some View {
        HStack(spacing: 4) {
            let stars = shelf.state(book).rating
            if stars > 0 {
                Image(systemName: "star.fill")
                Text("\(stars).0")
            } else {
                if let year = book.year {
                    Text(String(year))
                    Text("·")
                }
                Text(book.publisher)
            }
        }
        .font(.footnote).foregroundStyle(.secondary)
        .padding(.bottom, 51)
    }

    private var getBook: some View {
        Button {
            if shelf.owns(book) { shelf.open(book) }
            else { shelf.acquire(book) }
        } label: {
            Text(shelf.owns(book) ? book.button.uppercased() : "GET")
                .font(.subheadline.bold())
                .padding(.horizontal, 18).padding(.vertical, 6)
                .overlay(Capsule().stroke(lineWidth: 1.5))
                .frame(minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(shelf.owns(book) ? book.button : "Get") \(book.title)")
        .accessibilityIdentifier("action." + book.id)
    }
}
