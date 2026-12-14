import Foundation

/// A single skeleton supports the full flight pose and the folded wings on stage.
/// Coordinates start at the knot of Mica's scarf. Each arm rotates around its
/// shoulder and elbow, so the hand always follows the forearm.
struct MicaPose {
    enum Setting: CaseIterable {
        case flight, stage, salute
    }

    struct Arm {
        let shoulder: CGPoint
        let elbow: CGPoint
        let hand: CGPoint
    }

    static let waveDuration: Double = 2.6
    static let upperLength: Double = 43
    static let forearmLength: Double = 44

    let setting: Setting
    let clock: Double
    let wave: Double
    let wrist: Double
    let lean: Double
    let lift: Double
    let beat: Double
    let eyes: Double
    let mouth: Double

    var width: Double {
        switch setting {
        case .flight: 382
        case .stage: 252
        case .salute: 294
        }
    }
    var height: Double { 380 }

    init(setting: Setting, time: Double, speaking: Bool = false, waveSeconds: Double? = nil) {
        self.setting = setting
        let t = time.isFinite ? time : 0
        clock = t
        let elapsed = max(0, min(waveSeconds ?? 0, Self.waveDuration))
        func ease(_ value: Double) -> Double {
            let k = min(1, max(0, value))
            return k * k * (3 - 2 * k)
        }
        let raise = ease(elapsed / 0.38)
        let settle = ease((Self.waveDuration - elapsed) / 0.45)
        wave = setting == .flight ? raise * settle : 0
        wrist = 24 * sin((elapsed - 0.38) * 2 * .pi / 0.56) * wave
        lean = 3 * sin(t * 1.4) - wave * 7
        lift = 4 * sin(t * 2) - wave * 4
        beat = sin(t * 3.7)
        let phase = t.truncatingRemainder(dividingBy: 3.75)
        eyes = 1 - 0.94 * ease(1 - abs(phase - 2.54) / 0.105)
        mouth = speaking ? 11 + 7 * sin(t * 12) : wave * 15
    }

    /// The canvas draws the left and right limbs in mirrored local spaces.
    func arm(onRight: Bool) -> Arm {
        let signal = onRight ? wave : 0
        let resting = setting == .flight ? 26.0 : 34.0
        let shoulderAngle = setting == .salute ? 123 + beat * 4 :
            resting + beat * 3 + (115 - resting) * signal
        let elbowAngle = setting == .salute ? 148 + (onRight ? beat : -beat) * 7 :
            16 + 5 * cos(clock * 2.1) + signal * 124 + (onRight ? wrist : 0)
        let shoulder = CGPoint(x: 41, y: 29)
        let elbow = point(from: shoulder, degrees: shoulderAngle, length: Self.upperLength)
        let hand = point(from: elbow, degrees: elbowAngle, length: Self.forearmLength)
        return Arm(shoulder: shoulder, elbow: elbow, hand: hand)
    }

    private func point(from base: CGPoint, degrees: Double, length: Double) -> CGPoint {
        let angle = degrees * Double.pi / 180
        return CGPoint(x: base.x + length * sin(angle), y: base.y + length * cos(angle))
    }
}
