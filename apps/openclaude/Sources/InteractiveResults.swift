import SwiftUI

struct StudyPractice: View {
    @State var deck: StudyDeck
    private static let lavender = Color(red: 0.73, green: 0.72, blue: 0.98)

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Flashcards").font(.system(size: 23, weight: .semibold))
                    Text("\(deck.cards.count) \(deck.cards.count == 1 ? "term" : "terms") in this deck")
                        .foregroundStyle(.secondary).font(.subheadline)
                }
                Spacer()
                Button { deck.reset() } label: {
                    Image(systemName: "arrow.counterclockwise").frame(width: 44, height: 44)
                }.accessibilityIdentifier("study.restart").accessibilityLabel("Start over")
            }
            VStack(spacing: 12) {
                HStack {
                    Text(deck.card != nil ? "Card \(deck.current + 1) of \(deck.order.count)" : "Round complete")
                        .font(.system(size: 15, weight: .medium)).accessibilityIdentifier("study.counter")
                    Spacer()
                    Label("\(deck.known.count) correct", systemImage: "checkmark").font(.system(size: 14, weight: .medium))
                        .foregroundStyle(.black).padding(.horizontal, 13).padding(.vertical, 7)
                        .background(Color.white.opacity(0.94), in: Capsule()).accessibilityIdentifier("study.score")
                }
                ProgressView(value: deck.progress).tint(Color.white).animation(.easeOut(duration: 0.2), value: deck.progress)
            }
            if let card = deck.card { face(card) }
            else { summary }
        }
        .padding(22).frame(maxWidth: .infinity, alignment: .leading)
        .foregroundStyle(Color.white).environment(\.colorScheme, .dark)
    }

    private func face(_ card: StudyDeck.Card) -> some View {
        VStack(spacing: 16) {
            VStack(alignment: .leading, spacing: 18) {
                HStack {
                    Text(deck.revealed ? "ANSWER" : "QUESTION")
                        .font(.system(size: 11, weight: .semibold)).tracking(1)
                        .foregroundStyle(Self.lavender)
                        .padding(.horizontal, 12).padding(.vertical, 7)
                        .background(Self.lavender.opacity(0.15), in: Capsule())
                    Spacer()
                    Text("Q\(deck.current + 1)").font(.footnote).foregroundStyle(.secondary)
                }
                Text(verbatim: card.prompt).font(.system(size: 25, weight: .semibold)).italic(deck.revealed)
                    .accessibilityIdentifier("study.term")
                if deck.revealed {
                    Text(verbatim: card.answer).font(.system(size: 19)).lineSpacing(6)
                        .foregroundStyle(Color.white.opacity(0.86)).accessibilityIdentifier("study.definition")
                } else {
                    Text("Try to recall the definition before checking.").foregroundStyle(.secondary)
                }
                Spacer(minLength: 12)
            }.frame(maxWidth: .infinity, minHeight: 230, alignment: .topLeading)
                .padding(22).background(Color.white.opacity(0.085), in: RoundedRectangle(cornerRadius: 23))
            if deck.revealed {
                HStack(spacing: 11) {
                    Button { deck.grade(correct: false) } label: {
                        Label("Review", systemImage: "arrow.clockwise").frame(maxWidth: .infinity, minHeight: 52)
                            .background(Color.white.opacity(0.09), in: Capsule())
                    }.accessibilityIdentifier("study.again")
                    Button { deck.grade(correct: true) } label: {
                        Label("Got it", systemImage: "checkmark").frame(maxWidth: .infinity, minHeight: 52)
                            .foregroundStyle(Color.black).background(Self.lavender, in: Capsule())
                    }.accessibilityIdentifier("study.known")
                }
            } else {
                Button { deck.reveal() } label: {
                    Text("Show answer").frame(maxWidth: .infinity, minHeight: 52)
                        .foregroundStyle(Color.black).background(Self.lavender, in: Capsule())
                }.accessibilityIdentifier("study.reveal")
            }
        }.buttonStyle(.plain)
    }

    private var summary: some View {
        VStack(spacing: 23) {
            Image(systemName: deck.remaining == 0 ? "checkmark.circle" : "rectangle.on.rectangle")
                .font(.system(size: 48)).foregroundStyle(Self.lavender)
            Text(deck.remaining == 0 ? "You’ve got the whole deck." : "\(deck.remaining) left to review")
                .font(.title3.weight(.semibold)).multilineTextAlignment(.center)
                .accessibilityIdentifier("study.summary")
            Button {
                if deck.remaining == 0 { deck.reset() } else { deck.reviewMissed() }
            } label: {
                Text(deck.remaining == 0 ? "Practice again" : "Review missed cards")
                    .frame(maxWidth: .infinity, minHeight: 52)
                    .foregroundStyle(Color.black).background(Self.lavender, in: Capsule())
            }.buttonStyle(.plain).accessibilityIdentifier("study.review")
        }.padding(21).padding(.vertical, 22)
            .frame(maxWidth: .infinity).background(Color.white.opacity(0.085), in: RoundedRectangle(cornerRadius: 23))
    }
}

struct MailDraftPreview: View {
    let mail: EmailPreview
    let use: (String) -> Void
    @Binding var short: Bool
    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack(spacing: 11) {
                Image(systemName: "envelope")
                Text(mail.subject).font(.headline)
            }
            Divider()
            if mail.body != mail.concise {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 9) {
                        choice(false, "A", "Warm and personal")
                        choice(true, "B", "Concise")
                    }
                }
            }
            Group {
                Text("Subject").font(.subheadline).foregroundStyle(Clay.quiet)
                Text(verbatim: mail.subject).font(.system(size: 21, weight: .medium, design: .serif))
                    .textSelection(.enabled)
                Text("Body").font(.subheadline).foregroundStyle(Clay.quiet)
                Text(verbatim: short ? mail.concise : mail.body).font(.system(size: 19, design: .serif))
                    .lineSpacing(6).textSelection(.enabled).accessibilityIdentifier("mail.body")
            }
            if short {
                Button { use(mail.value(short: true)) } label: {
                    Label("Save as new version", systemImage: "plus.rectangle.on.rectangle")
                        .frame(maxWidth: .infinity, minHeight: 50).foregroundStyle(Clay.paper)
                        .background(Clay.inverted, in: Capsule())
                }.buttonStyle(.plain).accessibilityIdentifier("mail.save")
            }
        }.padding(20).frame(maxWidth: .infinity, alignment: .leading)
    }

    private func choice(_ value: Bool, _ mark: String, _ text: String) -> some View {
        Button { short = value } label: {
            HStack(spacing: 7) {
                Text(mark).font(.footnote.weight(.semibold)).frame(width: 22, height: 22)
                    .foregroundStyle(.white).background(short == value ? Color.blue : Color.gray, in: Circle())
                Text(text).font(.subheadline.weight(.medium))
            }.foregroundStyle(short == value ? Color.blue : Clay.quiet).padding(8).padding(.trailing, 6)
                .background(short == value ? Color.blue.opacity(0.12) : Clay.bubble, in: Capsule())
        }.buttonStyle(.plain).accessibilityIdentifier("mail." + mark)
    }
}
