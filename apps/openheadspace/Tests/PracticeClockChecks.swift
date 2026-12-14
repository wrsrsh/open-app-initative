import Foundation

@main
enum PracticeClockChecks {
    static func main() {
        // A late callback must not mark a session completed if the timer
        // should have paused playback earlier. The next update can resume.
        let delayed = PracticeStep(from: 12, to: 100, duration: 60, remaining: 3)
        precondition(delayed.position == 15 && delayed.elapsed == 3)
        precondition(delayed.pause && delayed.timer == nil)
        let next = PracticeStep(from: delayed.position, to: 19, duration: 60, remaining: delayed.timer)
        precondition(next.position == 19 && next.elapsed == 4 && !next.pause)
        let tie = PracticeStep(from: 57, to: 90, duration: 60, remaining: 3)
        precondition(tie.position == 60 && !tie.pause && tie.timer == nil)
        let natural = PracticeStep(from: 58, to: 80, duration: 60, remaining: 12)
        precondition(natural.position == 60 && natural.elapsed == 2 && !natural.pause)
        let seek = PracticeStep(from: 124, to: 120, duration: 200, remaining: 5)
        precondition(seek.position == 124 && seek.elapsed == 0 && seek.timer == 5)
        let stale = PracticeStep(from: 124, to: .nan, duration: 200, remaining: 5)
        precondition(stale == seek)
        let combined = PracticeStep(from: 9, to: 22, duration: 60, remaining: 15)
        precondition(combined.elapsed == 13 && combined.timer == 2)
        for gap in [0.07, 0.1, 0.5, 7, 61, 121] {
            var timer: Double? = 15
            var current = 0.0
            var heard = 0.0
            for _ in 0..<250 {
                let update = PracticeStep(from: current, to: current + gap, duration: 90, remaining: timer)
                current = update.position
                heard += update.elapsed
                timer = update.timer
                if update.pause { break }
            }
            precondition(abs(heard - 15) < 1e-8 && timer == nil)
        }

        func cue(_ now: Double, reduced: Bool = false) -> BreathingCue {
            BreathingCue(position: now, duration: 60, fiveBreaths: true, reduceMotion: reduced)
        }
        for turn in 0..<5 {
            let t = Double(turn * 12)
            let begin = cue(t)
            let out = cue(t + 6)
            precondition(begin.remaining == 5 - turn && begin.inhaling && begin.phase == -1)
            precondition(out.remaining == begin.remaining && !out.inhaling && abs(out.phase - 1) < 1e-7)
            precondition(cue(t + 11.999).remaining == begin.remaining)
            precondition(cue(t + 6, reduced: true).phase == 0)
            precondition(cue(t + 6, reduced: true).label == begin.label)
        }
        precondition(cue(59.9).label == "Last breath" && cue(60).remaining == 0)
        precondition(cue(65).label == "Complete" && cue(-0.1).remaining == 5)
        for duration in [60.0, 120, 180] {
            let first = BreathingCue(position: 0, duration: duration, fiveBreaths: false, reduceMotion: false)
            let last = BreathingCue(position: duration - 0.1, duration: duration, fiveBreaths: false, reduceMotion: false)
            precondition(first.remaining == Int((duration / 8).rounded()))
            precondition(last.remaining == 1 && !last.inhaling)
        }
        print("Passed delayed playback, timer boundaries, listening time, breath counts and reduced motion")
    }
}
