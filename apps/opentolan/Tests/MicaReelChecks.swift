import Foundation

@main
enum MicaReelChecks {
    static func main() {
        var story = MicaReel()
        story.resume(at: 15)
        precondition(story.elapsed(at: 10) == 0)
        story.resume(at: 17)
        story.hold(true, at: 20)
        story.setInactive(true, at: 21)
        story.setInactive(false, at: 56)
        precondition(story.paused && story.elapsed(at: 112) == 5)
        story.hold(false, at: 119)
        story.setInactive(true, at: 125)
        story.hold(true, at: 126)
        story.hold(false, at: 128)
        precondition(story.inactive && story.elapsed(at: 162) == 11)
        story.setInactive(false, at: 170)
        precondition(story.elapsed(at: 173) == 14)
        story.rewind(at: 175)
        story.spin(drag: 125, width: 500)
        precondition(story.angle() == 90 && story.angle(drag: -250, width: 500) == 270)
        story.spin(drag: -30, width: 0)
        story.spin(drag: .nan, width: 1)
        story.spin(drag: .infinity, width: 1)
        precondition(story.angle() == 90 && story.elapsed(at: 181) == 6)
        story.adjust(clockwise: true)
        precondition(story.angle() == 135)
        story.hold(true, at: 181)
        story.rewind(at: 184)
        precondition(story.elapsed(at: 211) == 0 && story.angle() == 0)
        story.adjust(clockwise: false)
        precondition(story.angle() == 315)
        for width in [320.0, 393, 430, 768, 1024] {
            for i in -300...300 {
                var sample = MicaReel()
                sample.spin(drag: Double(i) * width / 100, width: width)
                let expected = Double((i + 300) % 100) * 3.6
                precondition(abs(sample.angle() - expected) < 0.00001)
            }
        }
        print("Checked paused and background timing, replay, adjustment and 3,005 crystal turns.")
    }
}
