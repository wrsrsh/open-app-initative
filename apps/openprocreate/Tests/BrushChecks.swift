import Foundation

enum BrushChecks {
    static func run() throws {
        let ordinary = BrushDynamics()
        let soft = BrushDynamics(firmness: 0, taper: 0)
        let hard = BrushDynamics(firmness: 1, taper: 1)
        precondition(BrushDynamics(firmness: -3, taper: 5).normalized == BrushDynamics(firmness: 0, taper: 1))
        precondition(BrushDynamics(firmness: .nan, taper: .infinity).normalized == ordinary)
        precondition(ordinary.weight(.nan) == 1 && ordinary.reduction(at: .infinity, tip: .liner) == 0)
        for strength in 0...100 {
            let profile = BrushDynamics(firmness: Double(strength) / 100, taper: Double(strength) / 100)
            var last = 0.0
            for reading in 0...120 {
                let raw = Double(reading) / 100
                let pressure = PencilTip.pressure(force: raw, maximum: 1)
                let output = profile.weight(pressure)
                precondition(output >= last && output <= 1)
                precondition(soft.weight(pressure) >= output && hard.weight(pressure) <= output)
                precondition(abs(ordinary.weight(pressure) - pressure) < 0.00001)
                last = output
            }
            precondition(profile.weight(1) == 1)
            for nib in Nib.allCases {
                var prior = 0.0
                for speed in stride(from: 0.0, through: 3600, by: 25) {
                    let reduction = profile.reduction(at: speed, tip: nib)
                    precondition(reduction >= prior && reduction < 1)
                    precondition(soft.reduction(at: speed, tip: nib) == 0)
                    prior = reduction
                }
            }
        }
        var tools = SwatchBook()
        tools.remember(Pigment(0xffcc33))
        let initial = tools
        var pad = tools.practiceSettings()
        pad.width = 0.34
        pad.flow = 0.75
        pad.smoothing = 0.66
        pad.dynamics = hard
        precondition(tools == initial && pad.color == Pigment(0xFFFFFF))
        tools.applyPractice(pad)
        precondition(tools.color == initial.color && tools.recent == initial.recent)
        precondition(tools.dynamics == hard && tools.flow == 0.75 && tools.width == 0.34)
        let ramp = BrushIllustration.stroke(tools, pressureRamp: true)
        let fast = BrushIllustration.stroke(tools, pressureRamp: false)
        precondition(ramp.points.count == 101 && fast.points.count == 101)
        precondition(ramp.points[0].force < ramp.points[50].force)
        precondition(fast.points[50].force < ramp.points[50].force)
        precondition(fast == BrushIllustration.stroke(tools, pressureRamp: false))
        tools.use(.script)
        tools.applyPractice(pad)
        precondition(tools.dynamics == ordinary)
        tools.dynamics = soft
        tools.activate(.eraser)
        precondition(tools.dynamics == ordinary)
        tools.dynamics = BrushDynamics(firmness: 0.74, taper: 0.21)
        let stored = try PropertyListEncoder().encode(tools)
        var reopened = try PropertyListDecoder().decode(SwatchBook.self, from: stored)
        precondition(reopened.dynamics.firmness == 0.74 && reopened.dynamics.taper == 0.21)
        reopened.activate(.brush)
        precondition(reopened.nib == .script && reopened.dynamics == soft)
        reopened.use(.studio)
        precondition(reopened.dynamics == hard)
        reopened.dynamics = ordinary
        precondition(reopened.responses?.count == 2)
        let prior = try PropertyListEncoder().encode(initial)
        let legacy = try PropertyListDecoder().decode(SwatchBook.self, from: prior)
        precondition(legacy.responses == nil && legacy.dynamics == ordinary)
        print("Verified 12,221 pressure inputs, 117,160 speed samples, independent tool and nib settings and preview isolation")
    }
}
