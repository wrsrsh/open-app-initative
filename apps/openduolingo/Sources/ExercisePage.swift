import SwiftUI

struct ExercisePage: View {
    @ObservedObject var academy: Academy
    let round: Round
    let phrase: Phrase
    let words: WordChoices
    @FocusState private var editing: Bool
    @State private var pause = false
    @State private var showGuide = false
    @State private var reordering = false
    @AccessibilityFocusState private var verdictFocused: Bool
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.verticalSizeClass) private var verticalSize
    @Environment(\.scenePhase) private var phase
    @Environment(\.accessibilityReduceMotion) private var reduce
    private var learner: Learner { academy.learner }
    private var kind: Challenge { round.recallTasks?[phrase.id] ?? phrase.kind }
    private var listening: Bool { kind == .listen || kind == .hearAndArrange }
    private var tiles: Bool { kind == .arrange || kind == .hearAndArrange }
    private var instruction: String {
        switch kind {
        case .picture: "Which one is “\(phrase.english)”?"
        case .translate: "Choose the meaning"
        case .listen: "What do you hear?"
        case .write: "Write this in \(learner.language.rawValue)"
        case .arrange: "Translate this sentence"
        case .hearAndArrange: "Tap the words you hear"
        }
    }
    private var inlineResult: Bool {
        typeSize.isAccessibilitySize || verticalSize == .compact
    }

    private var samePrompt: Bool {
        academy.learner.round?.id == round.id && academy.learner.round?.cursor == round.cursor
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            ScrollViewReader { reader in
                ScrollView {
                    question
                    if inlineResult, let checked = round.checked {
                        feedback(checked).id("response")
                    }
                }
                .scrollDismissesKeyboard(.interactively)
                .onChange(of: round.checked) { _, state in
                    if state != nil {
                        if inlineResult { reader.scrollTo("response", anchor: .bottom) }
                        verdictFocused = true
                    }
                }
            }
            if let checked = round.checked {
                if !inlineResult { feedback(checked) }
                next(checked)
            } else {
                Button("Check") {
                    guard samePrompt else { return }
                    editing = false
                    academy.quiet()
                    let date = academy.now
                    _ = academy.learner.check(date: date)
                }.buttonStyle(PushStyle()).disabled(!learner.canCheck).accessibilityIdentifier("check")
                    .padding(.horizontal, 18).padding(.bottom, 11).padding(.top, 8)
            }
        }
        .foregroundStyle(Color.pencil)
        .animation(reduce ? nil : .easeOut(duration: 0.18), value: round.checked)
        .alert("Save this lesson for later?", isPresented: $pause) {
            Button("Save and exit") { academy.exit() }.accessibilityIdentifier("exit")
            Button("Keep learning", role: .cancel) {}
        } message: { Text("Your answers and progress will be here when you come back.") }
        .sheet(isPresented: $showGuide) {
            PhraseGuide(academy: academy, phrase: phrase)
        }
        .task {
            if listening && !round.showText && !round.nextAvailable { academy.speak(phrase.display) }
            while !Task.isCancelled {
                do { try await Task.sleep(for: .seconds(1)) } catch { break }
                if phase == .active && !pause && !showGuide && samePrompt {
                    let date = academy.now
                    academy.learner.tick(date: date)
                }
            }
        }
        .onDisappear { academy.quiet() }
    }

    private var question: some View {
        VStack(alignment: .leading, spacing: 20) {
            if round.mode == .recall {
                Label("WORD REVIEW", systemImage: "rectangle.stack.fill")
                    .font(.caption.bold()).foregroundStyle(Color(red: 0.04, green: 0.36, blue: 0.62))
                    .accessibilityIdentifier("recall.prompt")
            }
            if round.retry {
                Label("TRY AGAIN", systemImage: "arrow.clockwise")
                    .font(.caption.bold()).foregroundStyle(.orange)
                    .accessibilityIdentifier("retry")
            }
            Text(instruction).font(.system(.title2, design: .rounded, weight: .black))
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("question.\(phrase.id)")
            if kind == .picture { pictures }
            else {
                if listening { playback }
                else { wordBalloon }
                if tiles { wordBank }
                else if kind == .write { textAnswer }
                else { meanings }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 18).padding(.vertical, 14)
    }

    private var header: some View {
        HStack(spacing: 12) {
            Button { editing = false; pause = true; academy.quiet() } label: {
                Image(systemName: "xmark").foregroundStyle(Color.gray).font(.title3.bold()).frame(width: 40, height: 44)
            }.accessibilityLabel("Pause").accessibilityIdentifier("pause")
            Segments(fraction: round.mode == .placement ? Double(round.recorded) / Double(round.queue.count) : round.fill)
            Label("\(round.correct)", systemImage: "star.fill")
                .font(.system(.subheadline, design: .rounded, weight: .black)).foregroundStyle(Color.gold)
                .accessibilityLabel("\(round.correct) correct")
        }.padding(.horizontal, 12)
    }
    private var pictures: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: typeSize.isAccessibilitySize ? 1 : 2), spacing: 14) {
            ForEach(learner.choices) { item in
                Button {
                    guard samePrompt else { return }
                    academy.learner.answer(item.local)
                    academy.speak(item.display)
                } label: {
                    VStack(spacing: 11) {
                        VocabularyArt(phraseID: item.id).frame(height: 90)
                        Text(item.display).font(.headline).multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                    }.frame(maxWidth: .infinity, minHeight: 128)
                }.buttonStyle(ChoiceStyle(selected: round.selection == item.local)).disabled(round.nextAvailable)
                    .accessibilityLabel(item.display)
                    .accessibilityHint("Picture of " + item.english)
                    .accessibilityIdentifier("answer.\(item.id)")
            }
        }
    }
    private var meanings: some View {
        VStack(spacing: 12) {
            ForEach(learner.choices) { item in
                let value = kind == .translate ? item.english : item.local
                Button { if samePrompt { academy.learner.answer(value) } } label: {
                    Text(kind == .translate ? item.english : item.display).frame(maxWidth: .infinity)
                }.buttonStyle(ChoiceStyle(selected: round.selection == value)).disabled(round.nextAvailable)
                    .accessibilityIdentifier("answer.\(item.id)")
            }
        }
    }
    private var wordBalloon: some View {
        HStack(spacing: 15) {
            if !typeSize.isAccessibilitySize { Pip().frame(width: 84) }
            VStack(alignment: .leading) {
                TalkBox(text: kind == .translate ? phrase.display : phrase.english)
                if kind == .translate {
                    Button { academy.speak(phrase.local) } label: {
                        Label("Hear it", systemImage: "speaker.wave.2.fill").font(.subheadline.bold()).padding(6)
                    }.foregroundStyle(Color.pool).accessibilityIdentifier("hear")
                }
            }
        }
    }
    private var textAnswer: some View {
        let pad = SpellingPad(phrase, language: learner.language)
        let tiled = round.usingLetters ?? false
        return VStack(alignment: .leading, spacing: 12) {
            if tiled {
                LetterTiles(pad: pad, selection: round.selection) { value in
                    if samePrompt { academy.learner.answer(value) }
                }
                .disabled(round.nextAvailable)
            } else {
                TextField(learner.language.rawValue, text: Binding(
                    get: { academy.learner.round?.selection ?? "" },
                    set: { if samePrompt { academy.learner.answer($0) } }
                ), axis: .vertical)
                .lineLimit(2...4).padding(.horizontal, 17).padding(.vertical, 16)
                .textInputAutocapitalization(.never).autocorrectionDisabled().focused($editing)
                .background(Color(white: 0.97), in: RoundedRectangle(cornerRadius: 14))
                .overlay(RoundedRectangle(cornerRadius: 14).stroke(editing ? Color.pool : Color.outline, lineWidth: 2))
                .disabled(round.nextAvailable).accessibilityIdentifier("written")
            }
            if !round.nextAvailable {
                let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading)) : AnyLayout(HStackLayout(spacing: 18))
                layout {
                    if round.hintShown != true {
                        Button {
                            if samePrompt { academy.learner.track.attempt?.hintShown = true }
                        } label: {
                            Label("Show a hint", systemImage: "lightbulb").frame(minHeight: 44)
                        }
                        .accessibilityIdentifier("hint")
                    }
                    Button {
                        guard samePrompt else { return }
                        editing = false
                        academy.learner.track.attempt?.usingLetters = !tiled
                    } label: {
                        Label(tiled ? "Keyboard" : "Letter tiles",
                              systemImage: tiled ? "keyboard" : "square.grid.3x2")
                            .frame(minHeight: 44)
                    }
                    .accessibilityIdentifier("letter.mode")
                }
                .font(.callout.weight(.bold))
                .foregroundStyle(Color(red: 0.02, green: 0.4, blue: 0.64))
                if round.hintShown == true {
                    Text(pad.hint).font(.callout).accessibilityIdentifier("hint.text")
                }
            }
        }
    }
    private var playback: some View {
        VStack(spacing: 13) {
            HStack(spacing: 18) {
                soundButton("speaker.wave.3.fill", false)
                soundButton("tortoise.fill", true)
            }
            if round.showText {
                Text(phrase.display).font(.title3.bold()).accessibilityIdentifier("transcript")
            } else {
                Button("Use text instead") { academy.quiet(); academy.learner.track.attempt?.showText = true }
                    .font(.subheadline.bold()).foregroundStyle(Color.pool).accessibilityIdentifier("use.text")
            }
        }.frame(maxWidth: .infinity)
    }
    private func soundButton(_ icon: String, _ slow: Bool) -> some View {
        Button { academy.speak(phrase.local, slow: slow) } label: {
            Image(systemName: icon).font(.system(size: slow ? 26 : 38, weight: .bold))
                .foregroundStyle(.white).frame(width: slow ? 65 : 92, height: slow ? 65 : 92)
                .background(Color.pool, in: RoundedRectangle(cornerRadius: 22))
                .shadow(color: Color.blue.opacity(0.7), radius: 0, y: 4)
        }.accessibilityLabel(slow ? "Play slowly" : "Play again").accessibilityIdentifier(slow ? "slow" : "again")
    }

    private var wordBank: some View {
        VStack(alignment: .leading, spacing: 12) {
            if words.answer.isEmpty {
                Text("Tap words below").foregroundStyle(.secondary).font(.callout)
                    .frame(minHeight: 47).padding(.horizontal, 10)
            } else {
                TileRun {
                    ForEach(Array(words.answer.enumerated()), id: \.element.id) { i, chip in
                        placed(chip, position: i)
                    }
                }
            }
            Divider()
            TileRun {
                ForEach(words.bank) { chip in
                    tile(chip, above: false)
                }
            }
            if !words.answer.isEmpty && !round.nextAvailable {
                HStack(spacing: 11) {
                    Button {
                        reordering.toggle()
                    } label: {
                        Label(reordering ? "Done" : "Reorder",
                              systemImage: reordering ? "checkmark" : "arrow.left.arrow.right")
                            .frame(minHeight: 44)
                    }
                    .disabled(words.answer.count < 2 && !reordering)
                    .accessibilityIdentifier("words.reorder")
                    Spacer(minLength: 4)
                    Button {
                        if academy.learner.clearWords(in: round.id, at: round.cursor) {
                            reordering = false
                        }
                    } label: {
                        Label("Clear", systemImage: "delete.left").frame(minHeight: 44)
                    }
                    .accessibilityIdentifier("words.clear")
                }
                .font(.callout.bold()).foregroundStyle(Color(red: 0.02, green: 0.4, blue: 0.64))
                Text("\(words.answer.count) of \(phrase.tiles.count) words")
                    .font(.footnote).foregroundStyle(.secondary).accessibilityIdentifier("words.count")
            }
        }.disabled(round.nextAvailable)
    }

    private func placed(_ chip: WordChoices.Tile, position: Int) -> some View {
        HStack(spacing: 3) {
            if reordering && !round.nextAvailable {
                shift(chip, direction: -1).disabled(position == 0)
            }
            tile(chip, above: true)
                .accessibilityValue("Word \(position + 1) of \(words.answer.count)")
                .accessibilityActions {
                    if position > 0 { Button("Move earlier") { move(chip, direction: -1) } }
                    if position + 1 < words.answer.count { Button("Move later") { move(chip, direction: 1) } }
                }
            if reordering && !round.nextAvailable {
                shift(chip, direction: 1).disabled(position + 1 == words.answer.count)
            }
        }
    }

    private func move(_ chip: WordChoices.Tile, direction: Int) {
        academy.learner.moveWord(chip.id, by: direction, in: round.id, at: round.cursor)
    }

    private func shift(_ chip: WordChoices.Tile, direction: Int) -> some View {
        Button { move(chip, direction: direction) } label: {
            Image(systemName: direction < 0 ? "chevron.left" : "chevron.right")
                .frame(width: 44, height: 44).contentShape(Rectangle())
        }
        .accessibilityLabel("Move \(chip.word) \(direction < 0 ? "earlier" : "later")")
        .accessibilityIdentifier((direction < 0 ? "before." : "after.") + String(chip.id))
    }
    private func tile(_ chip: WordChoices.Tile, above: Bool) -> some View {
        let taken = !above && chip.chosen
        return Button {
            guard let shown = academy.learner.round,
                  shown.id == round.id, shown.cursor == round.cursor else { return }
            academy.learner.toggleTile(chip.id)
            if academy.learner.round?.tiles.isEmpty == true { reordering = false }
        } label: {
            Text(chip.word)
                .font(.system(.body, design: .rounded, weight: .semibold))
                .padding(.horizontal, 13).padding(.vertical, 11)
                .opacity(taken ? 0 : 1)
                .background(taken ? Color.outline : Color.white, in: RoundedRectangle(cornerRadius: 12))
                .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Color.outline, lineWidth: 2))
                .background(RoundedRectangle(cornerRadius: 12).fill(Color.outline).offset(y: 2))
                .contentShape(Rectangle())
        }.buttonStyle(.plain).disabled(taken).accessibilityHidden(taken)
            .accessibilityHint(above ? "Return to word bank" : "Add to answer")
            .accessibilityIdentifier((above ? "return." : "tile.") + String(chip.id))
    }
    private func feedback(_ right: Bool) -> some View {
        let note = AnswerNote.make(language: learner.language, phrase: phrase,
                                   input: round.selection, kind: kind, correct: right)
        let ink = right ? Color(red: 0.17, green: 0.44, blue: 0.05) : Color(red: 0.7, green: 0.1, blue: 0.17)
        return VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 10) {
                Image(systemName: right ? "checkmark.circle.fill" : "xmark.circle.fill")
                    .font(.title).accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 3) {
                    Text(right ? "Nicely done!" : "Correct answer")
                        .font(.title3.bold()).accessibilityIdentifier(right ? "correct" : "try.again")
                        .accessibilityFocused($verdictFocused)
                    Text(phrase.display + " · " + phrase.english)
                        .font(.callout.weight(.medium)).fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("translation")
                }
                Spacer(minLength: 0)
                Button { academy.speak(phrase.display) } label: {
                    Image(systemName: "speaker.wave.2.fill").font(.title3).frame(width: 44, height: 44)
                }.accessibilityLabel("Listen").accessibilityIdentifier("listen.back")
            }
            if note.focus != .example {
                Text(note.message).font(.callout).fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("feedback.tip")
            }
            Button {
                academy.quiet()
                showGuide = true
            } label: {
                Label(phrase.id % 10 >= 5 ? "Sentence notes" : "Study this word", systemImage: "book.fill")
                    .font(.callout.bold()).frame(minHeight: 44)
            }
            .accessibilityIdentifier("feedback.study")
        }
        .foregroundStyle(ink).padding(.horizontal, 18).padding(.top, 14)
        .background((right ? Color.grass : Color.coral).opacity(0.14))
    }

    private func next(_ right: Bool) -> some View {
        Button(right ? "Continue" : "Got it") {
            academy.quiet()
            if samePrompt {
                let date = academy.now
                _ = academy.learner.advance(date: date)
            }
        }
        .buttonStyle(PushStyle(color: right ? .grass : .coral, dark: right ? .forest : .red))
        .accessibilityIdentifier("continue.answer")
        .padding(.horizontal, 18).padding(.bottom, 12).padding(.top, 8)
        .background((right ? Color.grass : Color.coral).opacity(0.14).ignoresSafeArea(edges: .bottom))
    }
}

struct TileRun: Layout {
    private func proposal(_ view: LayoutSubview, limit: CGFloat) -> ProposedViewSize {
        guard limit.isFinite, view.sizeThatFits(.unspecified).width > limit else { return .unspecified }
        return ProposedViewSize(width: max(0, limit), height: nil)
    }
    private func measure(_ width: CGFloat?, _ views: Subviews) -> (origins: [CGPoint], size: CGSize) {
        let limit = width ?? .infinity
        var row: CGFloat = 0
        var x: CGFloat = 0
        var y: CGFloat = 0
        var actual: CGFloat = 0
        var origins = [CGPoint]()
        for view in views {
            let size = view.sizeThatFits(proposal(view, limit: limit))
            if x > 0 && x + size.width > limit {
                x = 0
                y += row + 10
                row = 0
            }
            origins.append(CGPoint(x: x, y: y))
            actual = max(actual, x + size.width)
            x += size.width + 8
            row = max(row, size.height)
        }
        return (origins, CGSize(width: width ?? actual, height: y + row))
    }
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        measure(proposal.width, subviews).size
    }
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let result = measure(bounds.width, subviews)
        for (view, pt) in zip(subviews, result.origins) {
            view.place(at: CGPoint(x: bounds.minX + pt.x, y: bounds.minY + pt.y),
                       proposal: self.proposal(view, limit: bounds.width))
        }
    }
}

struct ResultPage: View {
    @ObservedObject var academy: Academy
    let receipt: LessonReceipt
    private var title: String {
        switch receipt.mode {
        case .placement: "Start with lesson \(receipt.unlocked + 1)!"
        case .review: "Practice complete!"
        case .recall: "Recall complete!"
        case .path: "Lesson complete!"
        case .replay: "Lesson refreshed!"
        }
    }
    @Environment(\.dynamicTypeSize) private var typeSize
    var body: some View {
        VStack(spacing: 15) {
            GeometryReader { size in
                ScrollView {
                    VStack(spacing: 19) {
                        Pip(bright: true).frame(width: 157, height: 157)
                        Text(title).font(.system(.largeTitle, design: .rounded, weight: .black))
                            .multilineTextAlignment(.center).foregroundStyle(Color.orange)
                            .accessibilityIdentifier("finished")
                        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 9)) : AnyLayout(HStackLayout(spacing: 9))
                        layout {
                            stat("Total XP", "+\(receipt.points)", .gold, "xp")
                            stat("Time", String(format: "%d:%02d", receipt.time / 60, receipt.time % 60), .pool, "time")
                            stat("Right", "\(receipt.correct)/\(receipt.total)", .grass, "right")
                        }
                        if receipt.mode == .recall {
                            Text("Scheduled cards earn 2 XP on the first try. Early practice counts toward your time goal and streak.")
                                .font(.callout).multilineTextAlignment(.center).foregroundStyle(.secondary)
                                .accessibilityIdentifier("recall.explanation")
                        }
                        Label("\(academy.learner.streak(now: academy.now)) day streak", systemImage: "flame.fill")
                            .font(.title2.bold()).foregroundStyle(.orange)
                            .accessibilityIdentifier("result.streak")
                    }
                    .frame(maxWidth: .infinity, minHeight: size.size.height, alignment: .center)
                }
            }
            Button("Continue") {
                academy.learner.claim()
                if receipt.mode == .recall { academy.tab = 1 }
                academy.exit()
            }.buttonStyle(PushStyle()).accessibilityIdentifier("claim")
        }.padding(18)
    }
    private func stat(_ title: String, _ number: String, _ color: Color, _ id: String) -> some View {
        VStack {
            Text(title.uppercased()).font(.caption.bold()).foregroundStyle(Color.pencil).padding(.top, 5)
            Text(number).font(.title3.bold()).foregroundStyle(Color.pencil).padding(.vertical, 17)
                .frame(maxWidth: .infinity).background(.white, in: RoundedRectangle(cornerRadius: 11))
                .accessibilityIdentifier("result." + id)
        }.padding(3).frame(maxWidth: .infinity).background(color.opacity(0.64), in: RoundedRectangle(cornerRadius: 14))
    }
}
