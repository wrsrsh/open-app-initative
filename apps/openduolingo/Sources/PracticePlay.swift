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
    @Environment(\.scenePhase) private var phase
    let mode: ExtraMode
    init(academy: Academy, mode: ExtraMode) {
        self.academy = academy
        self.mode = mode
        _drill = State(initialValue: Drill(mode, seed: academy.study ? 0 : Int.random(in: 0..<200)))
    }
    private var puzzle: Puzzle { drill.puzzle }
    var body: some View {
        VStack(spacing: 15) {
            HStack {
                Button { academy.activity = nil } label: {
                    Image(systemName: "xmark").frame(width: 45, height: 45)
                }.accessibilityLabel("Exit practice").accessibilityIdentifier("leave.extra")
                Segments(fraction: drill.done ? 1 : Double(drill.progress) / 5)
                Text("\(drill.score) / 5").bold()
            }
            if drill.done {
                Spacer()
                Pip(bright: true).frame(width: 177)
                Text("Practice complete!").font(.title.bold())
                Text("+\(drill.score) XP").foregroundStyle(Color.orange).font(.title2.bold()).accessibilityIdentifier("bonus")
                Spacer()
                Button("Done") { academy.activity = nil }.buttonStyle(PushStyle()).accessibilityIdentifier("done")
            } else {
                ScrollView {
                    VStack(spacing: 23) {
                        Text(puzzle.prompt).font(.system(.title2, design: .rounded, weight: .black))
                            .accessibilityIdentifier("puzzle.\(drill.progress)")
                        Text(puzzle.detail).font(.system(mode == .grid || mode == .music ? .headline : .largeTitle, design: .rounded, weight: .bold))
                            .foregroundStyle(Color.pool).padding(.top, 11)
                        if mode == .grid { board }
                        if mode == .music { staff }
                        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 13) {
                            ForEach(Array(puzzle.options.enumerated()), id: \.offset) { i, choice in
                                Button {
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
                            Text(chosen == puzzle.answer ? "That’s right!" : "The answer is \(label(puzzle.answer))")
                                .font(.headline).foregroundStyle(chosen == puzzle.answer ? Color.forest : Color.coral)
                        }
                    }.padding(.vertical)
                }
                Button("Continue") {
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
        LazyVGrid(columns: Array(repeating: GridItem(.fixed(54)), count: 3)) {
            ForEach(Array(puzzle.board.enumerated()), id: \.offset) { _, n in
                Text(n == 0 ? "?" : String(n)).font(.title.bold()).frame(width: 49, height: 46)
                    .foregroundStyle(n == 0 ? Color.pool : .pencil)
                    .background(n == 0 ? Color.shallows : Color(white: 0.95), in: RoundedRectangle(cornerRadius: 9))
            }
        }
    }
    private var staff: some View {
        VStack(spacing: 9) {
            Text("𝄞").font(.system(size: 75)).accessibilityHidden(true)
                .frame(width: 238, height: 96, alignment: .leading)
                .background {
                    VStack(spacing: 14) {
                        ForEach(0..<5, id: \.self) { _ in Rectangle().fill(Color.gray).frame(height: 1) }
                    }
                }.overlay {
                    if puzzle.answer == 0 { Rectangle().frame(width: 34, height: 2).offset(y: 45) }
                    Ellipse().frame(width: 20, height: 15).rotationEffect(.degrees(-24))
                        .overlay(alignment: .trailing) { Rectangle().frame(width: 2, height: 41).offset(y: -21) }
                        .offset(y: 45 - Double(puzzle.answer) * 7.5)
                }.accessibilityElement(children: .ignore)
                .accessibilityLabel("Treble clef. \(puzzle.answer) steps above middle C.")
            if !academy.learner.muted {
                Button { muted = !piano.sound(puzzle.answer) } label: {
                    Label("Play note", systemImage: "speaker.wave.2.fill").padding(9)
                }.foregroundStyle(Color.pool).accessibilityIdentifier("tone")
            }
            if muted { Text("Use the note on the staff. Audio is unavailable.").font(.caption) }
        }
    }
}
