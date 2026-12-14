import Foundation

@main
enum PoseChecks {
    static func main() {
        let straight = MicaPose(setting: .flight, time: 0)
        let goodbye = MicaPose(setting: .flight, time: 0, waveSeconds: MicaPose.waveDuration)
        precondition(straight.eyes == 1 && straight.wave == 0 && goodbye.wave == 0)
        precondition(straight.arm(onRight: true).hand == goodbye.arm(onRight: true).hand)
        precondition(MicaPose(setting: .stage, time: 2.54).eyes < 0.1)
        precondition(MicaPose(setting: .flight, time: .nan).arm(onRight: true).hand == straight.arm(onRight: true).hand)
        let high = MicaPose(setting: .flight, time: 1, waveSeconds: 1)
        precondition(high.arm(onRight: true).hand.y < 0)
        precondition(high.arm(onRight: false).hand.y > 85)
        precondition(high.wave == 1 && high.mouth > 0)
        let welcome = MicaPose(setting: .salute, time: 0.4)
        precondition(welcome.arm(onRight: false).hand.y < 0 && welcome.arm(onRight: true).hand.y < 0)

        var checked = 0
        var lastWrist: CGPoint?
        var firstX = Double.greatestFiniteMagnitude
        var lastX = 0.0
        for pose in MicaPose.Setting.allCases {
            for frame in 0..<960 {
                let t = Double(frame) / 120
                let sample = MicaPose(setting: pose, time: t, speaking: true, waveSeconds: t)
                precondition((0...1).contains(sample.wave) && (0...1).contains(sample.eyes))
                precondition((4...18).contains(sample.mouth) && abs(sample.lift) <= 8)
                for right in [false, true] {
                    let arm = sample.arm(onRight: right)
                    precondition(abs(distance(arm.shoulder, arm.elbow) - MicaPose.upperLength) < 0.0001)
                    precondition(abs(distance(arm.elbow, arm.hand) - MicaPose.forearmLength) < 0.0001)
                    precondition(arm.elbow.x > arm.shoulder.x && arm.hand.x > arm.elbow.x)
                    for point in [arm.elbow, arm.hand] {
                        precondition(point.x + 17 < sample.width / 2)
                        precondition(abs(point.y + sample.lift) + 17 < sample.height / 2)
                    }
                    if pose == .flight && right {
                        if let previous = lastWrist { precondition(distance(arm.hand, previous) < 7) }
                        lastWrist = arm.hand
                        if sample.wave == 1 {
                            firstX = min(firstX, arm.hand.x)
                            lastX = max(lastX, arm.hand.x)
                        }
                    }
                    checked += 1
                }
            }
        }
        precondition(lastX - firstX > 20)
        print("Checked \(checked) arm poses, continuous waving, fixed bone lengths, blink and canvas bounds.")
    }

    static func distance(_ a: CGPoint, _ b: CGPoint) -> Double {
        hypot(a.x - b.x, a.y - b.y)
    }
}
