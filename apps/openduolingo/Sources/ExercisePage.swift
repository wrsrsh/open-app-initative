import SwiftUI

struct ExercisePage: View {
    @ObservedObject var academy: Academy
    let round: Round
    let phrase: Phrase
    let words: WordChoices
    @FocusState private var editing: Bool
    @State private var pause = false
    @State private var needHint = false
    @Environment(\.scenePhase) private var phase
    @Environment(\.accessibilityReduceMotion) private var reduce
    private var learner: Learner { academy.learner }
    private var kind: Challenge { phrase.kind }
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
    var body: some View {
        VStack(spacing: 0) {
            header
            ScrollView {
                VStack(alignment: .leading, spacing: 21) {
                    if round.retry {
                        Label("TRY AGAIN", systemImage: "arrow.clockwise").font(.caption.bold()).foregroundStyle(.orange)
                    }
                    Text(instruction).font(.system(.title2, design: .rounded, weight: .black))
                        .accessibilityIdentifier("question.\(phrase.id)")
                    if kind == .picture { pictures }
                    else {
                        if listening { playback }
                        else { wordBalloon }
                        if tiles { wordBank }
                        else if kind == .write { textAnswer }
                        else { meanings }
                    }
                }.frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 18).padding(.vertical, 14)
            }.scrollDismissesKeyboard(.interactively)
            if let checked = round.checked { feedback(checked) }
            else {
                Button("Check") {
                    editing = false
                    academy.quiet()
                    _ = academy.learner.check()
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
        .task {
            if listening && !round.showText && !round.nextAvailable { academy.speak(phrase.local) }
            while !Task.isCancelled {
                do { try await Task.sleep(for: .seconds(1)) } catch { break }
                if phase == .active && !pause && academy.learner.round?.id == round.id &&
                    academy.learner.round?.cursor == round.cursor { academy.learner.tick() }
            }
        }
        .onDisappear { academy.quiet() }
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
        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 14) {
            ForEach(learner.choices) { item in
                Button {
                    academy.learner.answer(item.local)
                    academy.speak(item.local)
                } label: {
                    VStack(spacing: 11) {
                        Text(item.symbol).font(.system(size: 63)).padding(.vertical, 12)
                        Text(item.display).font(.headline)
                    }.frame(maxWidth: .infinity, minHeight: 128)
                }.buttonStyle(ChoiceStyle(selected: round.selection == item.local)).disabled(round.nextAvailable)
                    .accessibilityIdentifier("answer.\(item.id)")
            }
        }
    }
    private var meanings: some View {
        VStack(spacing: 12) {
            ForEach(learner.choices) { item in
                let value = kind == .translate ? item.english : item.local
                Button { academy.learner.answer(value) } label: {
                    Text(kind == .translate ? item.english : item.display).frame(maxWidth: .infinity)
                }.buttonStyle(ChoiceStyle(selected: round.selection == value)).disabled(round.nextAvailable)
                    .accessibilityIdentifier("answer.\(item.id)")
            }
        }
    }
    private var wordBalloon: some View {
        HStack(spacing: 15) {
            Pip().frame(width: 84)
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
        VStack(alignment: .leading, spacing: 14) {
            TextField(learner.language.rawValue, text: Binding(
                get: { academy.learner.round?.selection ?? "" },
                set: { academy.learner.answer($0) }
            ), axis: .vertical)
                .lineLimit(2...4).padding(.horizontal, 17).padding(.vertical, 16)
                .textInputAutocapitalization(.never).autocorrectionDisabled().focused($editing)
                .background(Color(white: 0.97), in: RoundedRectangle(cornerRadius: 14))
                .overlay(RoundedRectangle(cornerRadius: 14).stroke(editing ? Color.pool : Color.outline, lineWidth: 2))
                .disabled(round.nextAvailable).accessibilityIdentifier("written")
            if needHint {
                Text("It starts with “\(String(phrase.display.prefix(1)))”.").font(.callout)
            } else {
                Button("Show a hint") { needHint = true }.foregroundStyle(Color.pool).accessibilityIdentifier("hint")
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
        VStack(alignment: .leading, spacing: 16) {
            if words.answer.isEmpty {
                Text("Tap words below").foregroundStyle(.secondary).font(.callout)
                    .frame(minHeight: 47).padding(.horizontal, 10)
            } else {
                TileRun {
                    ForEach(words.answer) { chip in
                        tile(chip, above: true)
                    }
                }
            }
            Divider()
            TileRun {
                ForEach(words.bank) { chip in
                    tile(chip, above: false)
                }
            }
        }.disabled(round.nextAvailable)
    }
    private func tile(_ chip: WordChoices.Tile, above: Bool) -> some View {
        let taken = !above && chip.chosen
        return Button {
            guard let shown = academy.learner.round,
                  shown.id == round.id, shown.cursor == round.cursor else { return }
            academy.learner.toggleTile(chip.id)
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
        let color = right ? Color.forest : Color.coral
        return VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 12) {
                Image(systemName: right ? "checkmark.circle.fill" : "xmark.circle.fill")
                    .font(.title)
                VStack(alignment: .leading, spacing: 3) {
                    Text(right ? "Nicely done!" : "Correct answer")
                        .font(.title3.bold()).accessibilityIdentifier(right ? "correct" : "try.again")
                    Text(phrase.display + " · " + phrase.english)
                        .font(.callout.weight(.medium)).fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("translation")
                }
                Spacer(minLength: 0)
                Button { academy.speak(phrase.local) } label: {
                    Image(systemName: "speaker.wave.2.fill").font(.title3).frame(width: 41, height: 44)
                }.foregroundStyle(color).accessibilityLabel("Listen").accessibilityIdentifier("listen.back")
            }.foregroundStyle(color)
            Button(right ? "Continue" : "Got it") {
                academy.quiet()
                if academy.learner.round?.id == round.id && academy.learner.round?.cursor == round.cursor {
                    _ = academy.learner.advance()
                }
            }.buttonStyle(PushStyle(color: right ? .grass : .coral, dark: right ? .forest : .red))
                .accessibilityIdentifier("continue.answer")
        }.padding(18).background(color.opacity(0.14).ignoresSafeArea(edges: .bottom))
    }
}

struct TileRun: Layout {
    private func measure(_ width: CGFloat?, _ views: Subviews) -> (origins: [CGPoint], size: CGSize) {
        let limit = width ?? .infinity
        var row: CGFloat = 0
        var x: CGFloat = 0
        var y: CGFloat = 0
        var actual: CGFloat = 0
        var origins = [CGPoint]()
        for view in views {
            let size = view.sizeThatFits(.unspecified)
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
            view.place(at: CGPoint(x: bounds.minX + pt.x, y: bounds.minY + pt.y), proposal: .unspecified)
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
        case .path: "Lesson complete!"
        case .replay: "Lesson refreshed!"
        }
    }
    var body: some View {
        VStack(spacing: 20) {
            Spacer()
            Pip(bright: true).frame(maxWidth: 176)
            Text(title).font(.system(.largeTitle, design: .rounded, weight: .black))
                .multilineTextAlignment(.center).foregroundStyle(Color.orange)
                .accessibilityIdentifier("finished")
            HStack {
                stat("Total XP", "+\(receipt.points)", .gold)
                stat("Time", String(format: "%d:%02d", receipt.time / 60, receipt.time % 60), .pool)
                stat("Right", "\(receipt.correct)/\(receipt.total)", .grass)
            }
            Label("\(academy.learner.streak()) day streak", systemImage: "flame.fill")
                .font(.title2.bold()).foregroundStyle(.orange)
            Spacer()
            Button("Continue") {
                academy.learner.claim()
                academy.exit()
            }.buttonStyle(PushStyle()).accessibilityIdentifier("claim")
        }.padding(18)
    }
    private func stat(_ title: String, _ number: String, _ color: Color) -> some View {
        VStack {
            Text(title.uppercased()).font(.caption.bold()).foregroundStyle(.white).padding(.top, 5)
            Text(number).font(.title3.bold()).foregroundStyle(Color.pencil).padding(.vertical, 17)
                .frame(maxWidth: .infinity).background(.white, in: RoundedRectangle(cornerRadius: 11))
        }.padding(3).frame(maxWidth: .infinity).background(color, in: RoundedRectangle(cornerRadius: 14))
    }
}
