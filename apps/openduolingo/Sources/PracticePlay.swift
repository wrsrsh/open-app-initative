import SwiftUI
import AVFoundation

/// A short plucked tone. Generate it only in response to a practice action.
final class Piano: ObservableObject {
    private let engine = AVAudioEngine()
    private let player = AVAudioPlayerNode()
    private let format = AVAudioFormat(standardFormatWithSampleRate: 44_100, channels: 1)
    init() {
        if let format {
            engine.attach(player)
            engine.connect(player, to: engine.mainMixerNode, format: format)
        }
    }
    func sound(_ n: Int) -> Bool {
        guard let format, Puzzle.frequencies.indices.contains(n),
              let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 34_000),
              let out = buffer.floatChannelData?[0] else { return false }
        let hz = Puzzle.frequencies[n]
        buffer.frameLength = buffer.frameCapacity
        for sample in 0..<Int(buffer.frameLength) {
            let t = Double(sample) / format.sampleRate
            let phase = 2 * Double.pi * t * hz
            let release = min(1.0, Double(Int(buffer.frameLength)-sample) / 1200)
            let shape = min(1, 140 * t) * exp(-4.2 * t) * release
            let tone = sin(phase) + 0.32 * sin(2 * phase) + 0.14 * sin(3 * phase)
            out[sample] = Float(0.23 * tone * shape)
        }
        player.stop()
        do {
            if !engine.isRunning { try engine.start() }
            player.scheduleBuffer(buffer, at: nil, options: .interrupts, completionHandler: nil)
            player.play()
            return true
        } catch { return false }
    }
    func silence() { player.stop(); engine.stop() }
}

struct PracticePlay: View {
    @ObservedObject var academy: Academy
    @StateObject private var piano = Piano()
    @State private var drill: Drill
    @State private var muted = false
    @State private var showHint = false
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.scenePhase) private var phase
    let mode: ExtraMode
    init(academy: Academy, mode: ExtraMode) {
        self.academy = academy
        self.mode = mode
        _drill = State(initialValue: Drill(mode, seed: academy.study ? 0 : Int.random(in: 0..<200)))
    }
    private var puzzle: Puzzle { drill.puzzle }
    private var optionColumns: [GridItem] {
        Array(repeating: GridItem(.flexible(), spacing: 14), count: typeSize.isAccessibilitySize ? 1 : 2)
    }
    var body: some View {
        VStack(spacing: 15) {
            HStack {
                Button { academy.activity = nil } label: {
                    Image(systemName: "xmark").frame(width: 45, height: 45)
                }.accessibilityLabel("Exit practice").accessibilityIdentifier("leave.extra")
                Segments(fraction: drill.done ? 1 : Double(drill.progress) / 5)
                    .accessibilityLabel("Practice progress")
                    .accessibilityValue(drill.done ? "Complete" : "Question \(drill.progress + 1) of 5")
                Text("\(drill.score) / 5").bold()
            }
            if drill.done {
                ScrollView {
                    VStack(spacing: 14) {
                        Pip(bright: true).frame(width: 166).accessibilityHidden(true)
                        Text("Practice complete!").font(.title.bold()).multilineTextAlignment(.center)
                            .accessibilityAddTraits(.isHeader)
                        Text("\(mode.rawValue) · \(drill.score) of 5 correct")
                            .font(.headline).multilineTextAlignment(.center)
                        Text("+\(drill.score) XP").foregroundStyle(Color.orange).font(.title2.bold())
                            .accessibilityIdentifier("bonus")
                    }.frame(maxWidth: .infinity).padding(.vertical, 34)
                }
                Button("Done") { academy.activity = nil }.buttonStyle(PushStyle()).accessibilityIdentifier("done")
            } else {
                ScrollView {
                    VStack(spacing: 15) {
                        Text(puzzle.prompt).font(.system(.title2, design: .rounded, weight: .black))
                            .multilineTextAlignment(.center)
                            .accessibilityAddTraits(.isHeader)
                            .accessibilityIdentifier("puzzle.\(drill.progress)")
                        Text(puzzle.detail).font(.system(mode == .grid || mode == .music ? .headline : .largeTitle, design: .rounded, weight: .bold))
                            .multilineTextAlignment(.center)
                            .foregroundStyle(Color.blue).padding(.top, 4)
                        if mode == .grid { board }
                        if mode == .music { staff }
                        LazyVGrid(columns: optionColumns, spacing: 13) {
                            ForEach(Array(puzzle.options.enumerated()), id: \.offset) { i, choice in
                                Button {
                                    showHint = false
                                    drill.tryAnswer(choice)
                                    if mode == .music && !academy.learner.muted {
                                        muted = !piano.sound(choice)
                                    }
                                } label: {
                                    Text(label(choice)).font(.title2.bold()).frame(maxWidth: .infinity)
                                }.buttonStyle(ChoiceStyle(selected: drill.selected == choice))
                                    .disabled(drill.selected != nil).accessibilityIdentifier("option.\(i)")
                            }
                        }.padding(.horizontal, 2)
                        if let chosen = drill.selected {
                            explanation(chosen)
                        } else {
                            hint
                        }
                    }.padding(.vertical)
                }.id(drill.progress)
                Button("Continue") {
                    showHint = false
                    piano.silence()
                    if let earned = drill.next() { academy.learner.completeActivity(mode.rawValue, correct: earned, date: academy.now) }
                }.buttonStyle(PushStyle()).disabled(drill.selected == nil).accessibilityIdentifier("next.extra")
            }
        }.padding(18).foregroundStyle(Color.pencil)
            .onDisappear { piano.silence() }
            .onChange(of: phase) { _, phase in if phase != .active { piano.silence() } }
    }
    private func label(_ n: Int) -> String {
        mode == .music ? Puzzle.notes[n] : String(n) + (mode == .price ? "¢" : "")
    }
    private var board: some View {
        VStack(spacing: 7) {
            ForEach(Array(puzzle.rowDescriptions.enumerated()), id: \.offset) { row, description in
                HStack(spacing: 7) {
                    ForEach(0..<3, id: \.self) { column in
                        let n = puzzle.board[row * 3 + column]
                        Text(n == 0 ? "?" : String(n))
                            .font(.system(.title, design: .rounded, weight: .bold))
                            .frame(minWidth: 48, minHeight: 46)
                            .padding(3)
                            .foregroundStyle(n == 0 ? Color.pool : .pencil)
                            .background(n == 0 ? Color.shallows : Color(white: 0.95), in: RoundedRectangle(cornerRadius: 10))
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(description)
                .accessibilityIdentifier("number.row.\(row)")
            }
        }
    }

    private var staff: some View {
        VStack(spacing: 9) {
            TrebleStaff(pitch: puzzle.answer)
            if !academy.learner.muted {
                Button { muted = !piano.sound(puzzle.answer) } label: {
                    Label("Play note", systemImage: "speaker.wave.2.fill").padding(12)
                }.foregroundStyle(Color.pool).accessibilityIdentifier("tone")
            }
            if muted { Text("Use the note on the staff. Audio is unavailable.").font(.caption) }
        }
    }

    private var hint: some View {
        VStack(spacing: 6) {
            Button {
                showHint.toggle()
            } label: {
                Label(showHint ? "Hide hint" : "Show hint", systemImage: "lightbulb.fill")
                    .font(.system(.callout, design: .rounded, weight: .bold))
                    .frame(minHeight: 44)
            }.foregroundStyle(Color.blue).accessibilityIdentifier("extra.hint")
            if showHint {
                Text(puzzle.hint).font(.body)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(14).frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.shallows, in: RoundedRectangle(cornerRadius: 16))
                    .accessibilityIdentifier("extra.strategy")
            }
        }
    }

    private func explanation(_ chosen: Int) -> some View {
        let correct = chosen == puzzle.answer
        let ink: Color = correct ? .forest : .coral
        return VStack(alignment: .leading, spacing: 8) {
            Label(correct ? "That’s right!" : "The answer is \(label(puzzle.answer))",
                  systemImage: correct ? "checkmark.circle.fill" : "arrow.uturn.backward.circle.fill")
                .font(.headline).foregroundStyle(ink)
                .accessibilityIdentifier("extra.feedback")
            Text(puzzle.explanation).fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("extra.working")
        }
        .padding(14).frame(maxWidth: .infinity, alignment: .leading)
        .background(ink.opacity(0.08), in: RoundedRectangle(cornerRadius: 16))
    }
}

/// One staff space spans two adjacent notes. A ledger line is needed only for middle C.
private struct TrebleStaff: View {
    let pitch: Int
    var body: some View {
        Canvas { context, size in
            let factor = min(size.width / 280, size.height / 130)
            context.translateBy(x: (size.width - 280 * factor) / 2, y: (size.height - 130 * factor) / 2)
            context.scaleBy(x: factor, y: factor)
            let pen = GraphicsContext.Shading.color(Color.pencil)
            var lines = Path()
            for row in 0..<5 {
                let y = CGFloat(29 + 16 * row)
                lines.move(to: CGPoint(x: 4, y: y))
                lines.addLine(to: CGPoint(x: 276, y: y))
            }
            context.stroke(lines, with: .color(.gray), lineWidth: 1.5)
            var clef = Path()
            clef.move(to: CGPoint(x: 36, y: 108))
            clef.addCurve(to: CGPoint(x: 55, y: 97), control1: CGPoint(x: 39, y: 122), control2: CGPoint(x: 60, y: 115))
            clef.addLine(to: CGPoint(x: 37, y: 32))
            clef.addCurve(to: CGPoint(x: 48, y: 9), control1: CGPoint(x: 34, y: 21), control2: CGPoint(x: 41, y: 12))
            clef.addCurve(to: CGPoint(x: 37, y: 47), control1: CGPoint(x: 62, y: 25), control2: CGPoint(x: 49, y: 37))
            clef.addCurve(to: CGPoint(x: 65, y: 83), control1: CGPoint(x: -2, y: 76), control2: CGPoint(x: 42, y: 111))
            clef.addCurve(to: CGPoint(x: 40, y: 63), control1: CGPoint(x: 80, y: 63), control2: CGPoint(x: 56, y: 51))
            clef.addCurve(to: CGPoint(x: 43, y: 80), control1: CGPoint(x: 31, y: 70), control2: CGPoint(x: 35, y: 78))
            context.stroke(clef, with: pen, style: StrokeStyle(lineWidth: 5, lineCap: .round, lineJoin: .round))
            context.fill(Path(ellipseIn: CGRect(x: 31, y: 101, width: 12, height: 12)), with: pen)

            let y = CGFloat(109 - 8 * pitch)
            if pitch == 0 {
                context.fill(Path(CGRect(x: 145, y: 108, width: 40, height: 2)), with: pen)
            }
            context.fill(Path(CGRect(x: 173, y: y - 46, width: 2.5, height: 45)), with: pen)
            context.translateBy(x: 165, y: y)
            context.rotate(by: .degrees(-24))
            context.fill(Path(ellipseIn: CGRect(x: -11, y: -7, width: 22, height: 14)), with: pen)
        }
        .aspectRatio(280.0 / 130.0, contentMode: .fit)
        .frame(maxWidth: 300)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Treble clef. Note \(Puzzle.positions[pitch]).")
        .accessibilityIdentifier("staff")
    }
}
