import SwiftUI

/// Opening an explanation or saving a bookmark never checks a prompt,
/// changes the learner's answer or spends a review.
struct PhraseGuide: View {
    @ObservedObject var academy: Academy
    let phrase: Phrase
    @Environment(\.dismiss) private var dismiss
    @State private var unavailable = false

    private var language: StudyLanguage { academy.learner.language }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 21) {
                    VStack(spacing: 9) {
                        VocabularyArt(phraseID: phrase.id).frame(width: 134, height: 112)
                        Text(phrase.display)
                            .font(.system(.largeTitle, design: .rounded, weight: .black))
                            .accessibilityIdentifier("guide.word")
                        Text(phrase.english).font(.title3).foregroundStyle(.secondary)
                        audio(phrase, id: "guide")
                    }
                    .frame(maxWidth: .infinity)
                    .multilineTextAlignment(.center)
                    .padding(.vertical, 17).padding(.horizontal, 12)
                    .background(Color.shallows, in: RoundedRectangle(cornerRadius: 24))
                    if unavailable {
                        Label(academy.learner.muted ?
                              "Speech is off in Profile. The word and example are available in writing." :
                              "A voice for this course is unavailable. You can still read the word and example.",
                              systemImage: "speaker.slash.fill")
                            .font(.callout).foregroundStyle(.secondary)
                            .accessibilityElement(children: .combine)
                            .accessibilityIdentifier("guide.silent")
                    }
                    if let note = LessonNote(language: language, phraseID: phrase.id) {
                        example(note)
                    }
                    if let record = academy.learner.track.words[phrase.id] {
                        let due = record.daysToReview(on: academy.now)
                        let card = WordCard(phrase: phrase, record: record, days: due)
                        VStack(alignment: .leading, spacing: 7) {
                            Label(card.dueText, systemImage: "calendar").font(.headline)
                                .accessibilityIdentifier("guide.due")
                            if record.attempts > 0 {
                                Text("Correct on \(record.correct) of \(record.attempts) attempts")
                                    .font(.callout).foregroundStyle(.secondary)
                                    .accessibilityIdentifier("guide.history")
                            }
                        }
                    }
                }
                .padding(.horizontal, 19).padding(.vertical, 14)
            }
            .foregroundStyle(Color.pencil)
            .navigationTitle(language.rawValue)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if academy.learner.track.words[phrase.id] != nil {
                    ToolbarItem(placement: .topBarLeading) {
                        SaveWordButton(academy: academy, phrase: phrase, identifier: "guide.save")
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }.accessibilityIdentifier("guide.close")
                }
            }
        }
        .onDisappear { academy.quiet() }
    }

    private func example(_ note: LessonNote) -> some View {
        VStack(alignment: .leading, spacing: 11) {
            Label("In this lesson", systemImage: "text.book.closed.fill")
                .font(.headline).foregroundStyle(Color.forest).accessibilityAddTraits(.isHeader)
            if phrase.id != note.sentence.id {
                Text(note.sentence.display).font(.title3.bold()).accessibilityIdentifier("guide.example")
                Text(note.sentence.english).font(.body).foregroundStyle(.secondary)
                audio(note.sentence, id: "example")
                Divider().padding(.vertical, 4)
            }
            Text(note.detail).font(.body).lineSpacing(3).fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("guide.note")
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(17)
        .overlay(RoundedRectangle(cornerRadius: 20).strokeBorder(Color.outline, lineWidth: 2))
    }

    private func audio(_ phrase: Phrase, id: String) -> some View {
        HStack(spacing: 12) {
            Button {
                unavailable = !academy.playSample(phrase.display)
            } label: {
                Label("Listen", systemImage: "speaker.wave.2.fill").frame(minHeight: 44)
            }
            .accessibilityLabel("Hear " + phrase.display)
            .accessibilityIdentifier(id + ".speak")
            Button {
                unavailable = !academy.playSample(phrase.display, slow: true)
            } label: {
                Image(systemName: "tortoise.fill").font(.title3).frame(width: 48, height: 44)
            }
            .accessibilityLabel("Hear " + phrase.display + " slowly")
            .accessibilityIdentifier(id + ".slow")
        }
        .font(.headline).foregroundStyle(Color(red: 0.04, green: 0.39, blue: 0.62))
        .buttonStyle(.plain)
    }
}

/// Letters can be entered repeatedly without changing the system keyboard.
/// This also serves learners who don't have a target-language input source.
struct LetterTiles: View {
    let pad: SpellingPad
    let selection: String
    let change: (String) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 13) {
            HStack(spacing: 9) {
                Text(selection.isEmpty ? "Tap letters below" : selection)
                    .foregroundStyle(selection.isEmpty ? Color.secondary : Color.pencil)
                    .font(.title3.weight(.semibold)).lineLimit(1...3)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityLabel("Your answer")
                    .accessibilityValue(selection)
                    .accessibilityIdentifier("pad.answer")
                Button { change(String(selection.dropLast())) } label: {
                    Image(systemName: "delete.left").frame(width: 44, height: 44)
                }
                .disabled(selection.isEmpty)
                .accessibilityLabel("Delete last letter").accessibilityIdentifier("pad.delete")
            }
            .padding(.horizontal, 11).padding(.vertical, 5)
            .background(Color.shallows, in: RoundedRectangle(cornerRadius: 15))
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 53), spacing: 8)], spacing: 10) {
                ForEach(pad.letters, id: \.self) { letter in
                    Button { change(selection + letter) } label: {
                        Group {
                            if letter == " " { Image(systemName: "arrow.left.and.right") }
                            else { Text(letter) }
                        }
                        .font(.title2.bold())
                        .frame(maxWidth: .infinity, minHeight: 47)
                        .background(.white, in: RoundedRectangle(cornerRadius: 12))
                        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Color.outline, lineWidth: 2))
                        .background(RoundedRectangle(cornerRadius: 12).fill(Color.outline).offset(y: 2))
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(letter == " " ? "Space" : letter)
                    .accessibilityIdentifier("pad.char." + (letter == " " ? "space" : letter))
                }
            }
        }
    }
}
