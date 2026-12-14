import Foundation

enum PosterChecks {
    static func run() {
        let start = Date(timeIntervalSinceReferenceDate: 82_000_000)
        let stamp: (Double) -> Date = { start.addingTimeInterval($0) }
        var clock = PosterClock(now: start)
        precondition(!clock.paused && clock.progress(at: stamp(0)) == 0)
        precondition(clock.progress(at: stamp(-1)) == 0.9375)
        precondition(clock.progress(at: stamp(4)) == 0.25)
        precondition(clock.progress(at: stamp(16)) == 0)
        clock.toggle(at: stamp(5))
        precondition(clock.paused && clock.progress(at: stamp(10_000)) == 0.3125)
        clock.seek(0.75, at: stamp(30))
        precondition(clock.progress(at: stamp(300)) == 0.75)
        clock.toggle(at: stamp(600))
        precondition(!clock.paused && clock.progress(at: stamp(602)) == 0.875)
        precondition(clock.progress(at: stamp(604)) == 0)
        clock.seek(0.375, at: stamp(712))
        precondition(clock.progress(at: stamp(713)) == 0.4375)
        clock.toggle(at: stamp(719))
        clock.seek(1.8)
        precondition(clock.progress(at: stamp(720)) == 1)
        clock.seek(.nan)
        precondition(clock.progress(at: stamp(721)) == 1)
        clock.seek(-0.4)
        precondition(clock.progress(at: stamp(722)) == 0)

        var levels = 0
        for frame in 0..<1536 {
            let phase = Double(frame) / 1536
            for lane in 0..<12 {
                let amplitude = PosterClock.level(lane, phase: phase)
                let next = PosterClock.level(lane, phase: phase + 1)
                precondition((0.13...1).contains(amplitude) && abs(amplitude - next) < 1e-9)
                levels += 1
            }
        }
        print("Verified poster pause, seek, resume and \(levels) repeating meter levels")
    }
}
