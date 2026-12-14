import SwiftUI

private extension Color {
    static var notebookBlue: Color { Color(red: 0.04, green: 0.36, blue: 0.62) }
    static var notebookEdge: Color { Color(red: 0.03, green: 0.25, blue: 0.43) }
}

struct WordbookPanel: View {
    @ObservedObject var academy: Academy
    @State private var open = false
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        TimelineView(.periodic(from: .now, by: 60)) { _ in
            let cards = academy.learner.library(on: academy.now)
            let due = cards.filter { $0.days == 0 }.count
            let paused = academy.learner.track.hasRecall
            VStack(alignment: .leading, spacing: 10) {
                Button { open = true } label: {
                    HStack(spacing: 14) {
                        if !typeSize.isAccessibilitySize, let first = cards.first {
                            BookCover(id: first.id).frame(width: 75, height: 85)
                        }
                        VStack(alignment: .leading, spacing: 5) {
                            Text("My words").font(.system(.title2, design: .rounded, weight: .black))
                            Text("\(cards.count) studied · \(cards.filter { $0.record.saved }.count) saved")
                                .font(.subheadline.weight(.semibold))
                            Text(summary(cards, due: due)).font(.footnote.bold())
                                .foregroundStyle(Color.notebookBlue)
                        }
                        Spacer(minLength: 0)
                        Image(systemName: "chevron.right").font(.headline).foregroundStyle(Color.notebookBlue)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("My words")
                .accessibilityValue("\(cards.count) studied, \(due) due")
                .accessibilityIdentifier("book.open")
                if paused || due > 0 {
                    let count = min(due, Learner.recallLength)
                    Button(paused ? "Resume recall" : "Review \(count) due") {
                        academy.startRecall(.due)
                    }
                    .buttonStyle(PushStyle(color: .notebookBlue, dark: .notebookEdge))
                    .accessibilityIdentifier("book.due")
                }
            }
            .padding(16)
            .background(Color.shallows, in: RoundedRectangle(cornerRadius: 21))
        }
        .sheet(isPresented: $open) {
            Wordbook(academy: academy) { scope, query in
                open = false
                academy.startRecall(scope, query: query)
            }
        }
    }

    private func summary(_ cards: [WordCard], due: Int) -> String {
        if due > 0 { return "\(due) due today" }
        if let days = cards.first?.days { return days == 1 ? "Next review tomorrow" : "Next review in \(days) days" }
        return "Study a word to add it here"
    }
}

private struct BookCover: View {
    let id: Int
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 10).fill(Color.pool)
                .frame(width: 54, height: 66).rotationEffect(.degrees(-18)).offset(x: -7, y: -4)
            RoundedRectangle(cornerRadius: 10).fill(Color.notebookBlue)
                .frame(width: 54, height: 66).rotationEffect(.degrees(-7)).offset(y: 1)
            VStack(spacing: 2) {
                VocabularyArt(phraseID: id).frame(width: 46, height: 39)
                Capsule().fill(Color.shallows).frame(width: 29, height: 5)
            }
            .frame(width: 54, height: 66)
            .background(.white, in: RoundedRectangle(cornerRadius: 10))
            .shadow(color: Color.notebookBlue.opacity(0.2), radius: 2, y: 3)
            .rotationEffect(.degrees(7)).offset(x: 7, y: 4)
        }.accessibilityHidden(true)
    }
}

private struct Wordbook: View {
    @ObservedObject var academy: Academy
    let start: (WordScope, String) -> Void
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var selected: WordScope = .all
    @State private var query = ""
    @State private var detail: Phrase?
    @State private var showingHelp = false
    @FocusState private var editing: Bool

    var body: some View {
        NavigationStack {
            TimelineView(.periodic(from: .now, by: 60)) { _ in
                let cards = academy.learner.library(selected, query: query, on: academy.now)
                VStack(spacing: 0) {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 15) {
                            search
                            filters
                            if cards.isEmpty { empty }
                            ForEach(cards) { card in
                                row(card)
                                Divider()
                            }
                        }
                        .padding(.horizontal, 18).padding(.vertical, 12)
                    }
                    .scrollDismissesKeyboard(.interactively)
                    .accessibilityIdentifier("book.list")
                    if !editing { practice(cards) }
                }
            }
            .foregroundStyle(Color.pencil)
            .navigationTitle(academy.learner.language.rawValue + " words")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Review schedule", systemImage: "questionmark.circle") {
                        editing = false
                        showingHelp = true
                    }.accessibilityIdentifier("book.help")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }.accessibilityIdentifier("book.close")
                }
            }
            .sheet(item: $detail) { phrase in
                PhraseGuide(academy: academy, phrase: phrase)
            }
            .sheet(isPresented: $showingHelp) { RecallGuide() }
        }
        .onDisappear { academy.quiet() }
    }

    private var search: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass").foregroundStyle(Color.secondary)
            TextField("Search both languages", text: $query)
                .textInputAutocapitalization(.never).autocorrectionDisabled()
                .focused($editing).submitLabel(.search).onSubmit { editing = false }
                .accessibilityIdentifier("book.search")
            if !query.isEmpty {
                Button {
                    query = ""
                    editing = false
                } label: {
                    Image(systemName: "xmark.circle.fill").frame(width: 44, height: 44)
                }
                .accessibilityLabel("Clear search").accessibilityIdentifier("book.clear")
            }
            if editing {
                Button {
                    editing = false
                } label: {
                    Image(systemName: "keyboard.chevron.compact.down").frame(width: 44, height: 44)
                }
                .accessibilityLabel("Hide keyboard").accessibilityIdentifier("book.keyboard")
            }
        }
        .frame(minHeight: 48).padding(.horizontal, 12)
        .background(Color(white: 0.965), in: RoundedRectangle(cornerRadius: 15))
        .overlay(RoundedRectangle(cornerRadius: 15).strokeBorder(editing ? Color.pool : Color.outline, lineWidth: 2))
    }

    private var filters: some View {
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 5)) : AnyLayout(HStackLayout(spacing: 7))
        return layout {
            ForEach(WordScope.allCases) { group in
                let chosen = selected == group
                Button {
                    editing = false
                    selected = group
                } label: {
                    Text(group.rawValue).font(.headline.bold())
                        .foregroundStyle(chosen ? Color.white : Color.pencil)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background(chosen ? Color.notebookBlue : Color(white: 0.95), in: Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(chosen ? .isSelected : [])
                .accessibilityIdentifier("book.filter." + group.rawValue)
            }
        }
    }

    private func row(_ card: WordCard) -> some View {
        HStack(spacing: 9) {
            Button {
                editing = false
                detail = card.phrase
            } label: {
                HStack(spacing: 14) {
                    if !typeSize.isAccessibilitySize {
                        VocabularyArt(phraseID: card.id).frame(width: 62, height: 52)
                    }
                    VStack(alignment: .leading, spacing: 4) {
                        Text(card.phrase.display).font(.headline.bold())
                        Text(card.phrase.english).font(.subheadline).foregroundStyle(.secondary)
                        Text(card.dueText).font(.footnote.bold())
                            .foregroundStyle(card.days == 0 ? Color.notebookBlue : Color.secondary)
                    }
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, minHeight: 61, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(card.phrase.display + ", " + card.phrase.english)
            .accessibilityValue(card.dueText)
            .accessibilityHint("See an example and play its pronunciation")
            .accessibilityIdentifier("book.word.\(card.id)")
            SaveWordButton(academy: academy, phrase: card.phrase, identifier: "book.save.\(card.id)")
        }
    }

    private var empty: some View {
        let text = !query.isEmpty ? "No matching words" :
            selected == .saved ? "No saved words" : "Nothing due today"
        let message = !query.isEmpty ? "Clear the search or change the filter." :
            selected == .saved ? "Tap a bookmark next to a word you want to practice." :
            "Choose All to practice ahead of schedule."
        return VStack(spacing: 14) {
            Image(systemName: !query.isEmpty ? "magnifyingglass" : selected == .saved ? "bookmark" : "calendar")
                .font(.largeTitle).foregroundStyle(Color.notebookBlue)
            Text(text).font(.title3.bold()).accessibilityIdentifier("book.empty")
            Text(message).font(.callout).foregroundStyle(.secondary)
        }
        .multilineTextAlignment(.center)
        .padding(.vertical, 38).frame(maxWidth: .infinity)
    }

    @ViewBuilder private func practice(_ cards: [WordCard]) -> some View {
        let pending = academy.learner.track.hasRecall
        let count = min(cards.count, Learner.recallLength)
        if pending || count > 0 {
            VStack(spacing: 10) {
                Divider()
                Text(pending ? "Your previous group is ready to resume." :
                     "Due cards earn 2 XP for a correct first try. Early practice counts toward your time goal.")
                    .font(.footnote).foregroundStyle(.secondary)
                    .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                Button(pending ? "Resume recall" : (count == 1 ? "Practice 1 card" : "Practice \(count) cards")) {
                    start(selected, query)
                }
                .buttonStyle(PushStyle(color: .notebookBlue, dark: .notebookEdge))
                .accessibilityIdentifier("book.practice")
            }
            .padding(.horizontal, 18).padding(.bottom, 10)
        }
    }
}

struct SaveWordButton: View {
    @ObservedObject var academy: Academy
    let phrase: Phrase
    let identifier: String

    var body: some View {
        let course = academy.learner.language
        let saved = academy.learner.track.words[phrase.id]?.saved == true
        Button {
            _ = academy.learner.toggleSaved(phrase.id, in: course)
        } label: {
            Image(systemName: saved ? "bookmark.fill" : "bookmark")
                .font(.title3.weight(.semibold)).foregroundStyle(Color.notebookBlue)
                .frame(width: 46, height: 46).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel((saved ? "Unsave " : "Save ") + phrase.display)
        .accessibilityAddTraits(saved ? .isSelected : [])
        .accessibilityIdentifier(identifier)
    }
}

private struct RecallGuide: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 17) {
                    BookCover(id: 50).frame(width: 80, height: 88)
                    Text("Make a little space").font(.title.bold())
                    Text("Each answer adds a word or sentence to this course’s wordbook. Correct answers come back after a day.")
                    TileRun {
                        ForEach(RecallRecord.intervals, id: \.self) { days in
                            Text(days == 1 ? "1 day" : "\(days) days")
                                .font(.callout.bold()).foregroundStyle(Color.notebookBlue)
                                .padding(11).background(Color.shallows, in: Capsule())
                        }
                    }
                    Text("Get it right when it’s due to extend the interval. A missed card returns today. Practicing early won’t push the date back.")
                    Text("Practice in short groups of up to five. Due cards earn 2 XP if your first answer is correct. Repeated tries still help with your time goal.")
                    Text("Your bookmarks and progress stay on this device. Each language has its own wordbook.")
                        .font(.callout).foregroundStyle(.secondary)
                }
                .padding(21).frame(maxWidth: .infinity, alignment: .leading)
            }
            .foregroundStyle(Color.pencil)
            .navigationTitle("Review schedule").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }.accessibilityIdentifier("schedule.close")
                }
            }
        }
    }
}
