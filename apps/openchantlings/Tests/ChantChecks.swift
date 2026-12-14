import Foundation

@main
struct ChantChecks {
    static func main() throws {
        try MoonGrove.check(CommandLine.arguments.dropFirst(2).first)
        for rate in [16000.0,44100,48000] {
            for f in [82.41,110.0,220,261.63,440,659.255,880] {
                let wave = (0..<4096).map { i -> Float in
                    let t = Double(i)/rate
                    return Float(0.21*sin(2 * .pi*f*t)+0.08*sin(4 * .pi*f*t)+0.04*cos(6 * .pi*f*t))
                }
                guard let value = PitchFinder.measure(wave,sampleRate:rate) else { fatalError("Rejected \(f) Hz") }
                let cents = abs(1200*log2(value.frequency/f))
                precondition(cents < 9 && value.confidence > 0.9,"\(value) \(cents) cents")
                if rate == 48000 { print(value.name,f,"Hz,",Int(cents.rounded()),"cents, confidence",value.confidence) }
            }
        }
        let quiet = (0..<4096).map { Float(0.001*sin(Double($0)/13)) }
        let silence = [Float](repeating:0,count:4096)
        precondition(PitchFinder.measure(quiet,sampleRate:48000) == nil)
        precondition(PitchFinder.measure(silence,sampleRate:48000) == nil)
        var seed: UInt32 = 8726
        let noise = (0..<4096).map { _ -> Float in
            seed = 1664525 &* seed &+ 1013904223
            return Float(seed)/Float(UInt32.max)-0.5
        }
        precondition(PitchFinder.measure(noise,sampleRate:48000) == nil)

        var preferences = ChoirPreferences()
        preferences.harmony = .dusk
        preferences.lead = .mallow
        let chord = preferences.chord(root:220,strength:0.9)
        precondition(chord.pitch[1] == 220 && abs(chord.pitch[2]-261.6256) < 0.01)
        preferences.toggle(.sprig)
        let muted = preferences.chord(root:220,strength:0.9)
        precondition(muted.gain[2] == 0 && muted.gain[1] == chord.gain[1])
        var metronome = PulseClock()
        for time in [0.0,0.5,1.0,1.5] { metronome.tap(at:time) }
        precondition(!metronome.tick(at:1.8) && metronome.tick(at:2.02) && !metronome.tick(at:2.03))
        metronome.reset()
        precondition(!metronome.tick(at:3.5))

        var recording = TakeBuilder()
        precondition(recording.finish(at:1,name:"Empty") == nil)
        recording.update(chord,at:0.1)
        var beat = muted
        beat.beat = 1
        recording.update(beat,at:0.6)
        let take = recording.finish(at:1.2,name:"Thirds")!
        precondition(take.valid && take.frame(at:0).silent && take.frame(at:0.4) == chord)
        precondition(take.frame(at:1) == beat && take.frame(at:2).silent)
        precondition(take.pulse(at:0.59) == 0 && take.pulse(at:0.6) == 1)
        precondition(abs(take.pulse(at:0.735)-0.5) < 0.0001)
        precondition(take.pulse(at:0.88) == 0 && take.pulse(at:take.duration) == 0)
        var changedPitch = chord
        changedPitch.beat = beat.beat
        changedPitch.pitch[0] = 330
        var phrase = TakeBuilder()
        phrase.update(beat,at:0.05)
        phrase.update(changedPitch,at:0.16)
        let replay = phrase.finish(at:0.84,name:"Bass")!
        precondition(abs(replay.pulse(at:0.17)-(1-0.12/0.27)) < 0.0001)
        precondition(replay.pulse(at:0.4) == 0)
        GroveMoviePlan.check(take)
        let data = take.wave()
        precondition(data.count == 44+44100*3)
        precondition(String(data:data.prefix(4),encoding:.ascii) == "RIFF")
        let samples = data.dropFirst(44).withUnsafeBytes { Array($0.bindMemory(to:Int16.self)) }
        let peak = samples.map { abs(Int($0)) }.max() ?? 0
        precondition(peak > 9000 && peak < 32767 && samples.prefix(4000).allSatisfy { $0 == 0 })
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at:folder) }
        let file = folder.appendingPathComponent("Performances.plist")
        let book = ChoirBook(settings:preferences,takes:[take])
        try book.save(file)
        let restored = try ChoirBook.load(file)
        precondition(restored == book)
        if let path = CommandLine.arguments.dropFirst().first { try data.write(to:URL(fileURLWithPath:path)) }
        print("Chant checks passed: silence and noise rejection, octave, intervals, drum timing, replay, persistence. Peak",peak)
    }
}
