import Foundation

/// Temporary modes like the eyedropper don't displace the previous drawing tool.
struct DrawingTools {
    private(set) var current = PaintTool.brush
    private(set) var previous = PaintTool.eraser
    var eraserToggle: PaintTool { current == .eraser ? previous : .eraser }

    mutating func recall(_ tool: PaintTool) {
        guard tool != current, [.brush,.smudge,.eraser].contains(tool) else { return }
        previous = current
        current = tool
    }
}

enum PencilTip {
    static func pressure(force: Double, maximum: Double) -> Double {
        guard maximum > 0, maximum.isFinite, force.isFinite else { return 1 }
        return 0.14 + min(1,max(0,force / maximum) * 1.4) * 0.86
    }

    /// Broaden the graphite footprint when using the side of the tip.
    static func width(_ weight: Double, altitude: Double, tip: Nib) -> Double {
        guard tip == .pencil, altitude.isFinite else { return weight }
        let inclination = 1 - sin(max(0,min(.pi/2,altitude)))
        return weight * (1 + inclination * inclination * 2.2)
    }
}

extension InkStroke {
    /// Forecast samples belong only to the current drawing pass. Confirmed
    /// samples remain the only source of edits, autosaves, history and export.
    func preview(with forecast: [InkPoint], smoothing: Double) -> Self {
        guard !forecast.isEmpty else { return self }
        var copy = self
        for point in forecast { copy.append(point,smoothing:smoothing) }
        return copy
    }
}

struct BrushSetup: Codable, Equatable {
    var nib: Nib
    var width: Double
    var flow: Double
    var smoothing: Double

    static func initial(_ tool: PaintTool) -> Self {
        switch tool {
        case .smudge: Self(nib:.wash,width:0.4,flow:0.65,smoothing:0.14)
        case .eraser: Self(nib:.studio,width:0.32,flow:1,smoothing:0.23)
        default: Self(nib:.studio,width:Nib.studio.width,flow:1,smoothing:0.25)
        }
    }
}

extension SwatchBook {
    private var brushSetup: BrushSetup {
        get { BrushSetup(nib:nib,width:width,flow:flow,smoothing:smoothing) }
        set {
            nib = newValue.nib
            width = newValue.width
            flow = newValue.flow
            smoothing = newValue.smoothing
        }
    }

    mutating func activate(_ tool: PaintTool) {
        let previous = activeTip ?? .brush
        let next = tool == .eraser || tool == .smudge ? tool : .brush
        guard next != previous else { return }
        var history = setups ?? [:]
        history[previous.rawValue] = brushSetup
        setups = history
        brushSetup = history[next.rawValue] ?? .initial(next)
        activeTip = next
    }

    mutating func use(_ tip: Nib) {
        guard nib != tip else { return }
        let tool = activeTip ?? .brush
        var history = setups ?? [:]
        history[tool.rawValue+":"+nib.rawValue] = brushSetup
        setups = history
        if let previous = history[tool.rawValue+":"+tip.rawValue] { brushSetup = previous }
        else { nib = tip; width = tip.width }
    }

    var dropTolerance: Int {
        get { min(255,max(0,threshold ?? 12)) }
        set { threshold = min(255,max(0,newValue)) }
    }
}

/// Tuning belongs to one tool and one tip. Midpoint values preserve the
/// response of archives written before these controls were introduced.
struct BrushDynamics: Codable, Equatable, Sendable {
    var firmness = 0.5
    var taper = 0.5

    var normalized: Self {
        func unit(_ value: Double) -> Double { value.isFinite ? max(0, min(1, value)) : 0.5 }
        return Self(firmness: unit(firmness), taper: unit(taper))
    }

    /// Input is the normalized Pencil pressure after the force floor. Touch
    /// has a constant input of 1, so a firmness change leaves it unaffected.
    func weight(_ input: Double) -> Double {
        guard input.isFinite else { return 1 }
        let value = max(0.08, min(1, input))
        let exponent = exp2(normalized.firmness * 2 - 1)
        return max(0.08, pow(value, exponent))
    }

    func reduction(at speed: Double, tip: Nib) -> Double {
        guard speed.isFinite else { return 0 }
        let response: Double = switch tip {
        case .liner: 0.06
        case .studio: 0.28
        case .script: 0.57
        case .pencil: 0.37
        case .wash, .gouache: 0.19
        case .spray, .scatter: 0.10
        }
        let drag = max(0, speed - 65)
        return min(0.94, response * normalized.taper * 2) * drag / (drag + 490)
    }
}

extension SwatchBook {
    private var dynamicsKey: String { (activeTip ?? .brush).rawValue + ":" + nib.rawValue }

    var dynamics: BrushDynamics {
        get { responses?[dynamicsKey]?.normalized ?? BrushDynamics() }
        set {
            var current = responses ?? [:]
            let next = newValue.normalized
            current[dynamicsKey] = next == BrushDynamics() ? nil : next
            responses = current.isEmpty ? nil : current
        }
    }

    /// The drawing pad starts from the selected tool but always deposits
    /// visible white pigment to show a tip's shape on a fresh dark surface.
    func practiceSettings() -> Self {
        var pad = Self()
        pad.color = Pigment(0xFFFFFF)
        pad.nib = nib
        pad.width = width
        pad.flow = flow
        pad.smoothing = smoothing
        pad.dynamics = dynamics
        return pad
    }

    mutating func applyPractice(_ pad: Self) {
        guard nib == pad.nib else { return }
        width = pad.width
        flow = pad.flow
        smoothing = pad.smoothing
        dynamics = pad.dynamics
    }
}

/// Input to the labeled example in Brush Studio. The drawing pad and the
/// artwork both use real input. These samples are never attached to a layer.
enum BrushIllustration {
    static let size = CGSize(width: 310, height: 84)

    static func stroke(_ settings: SwatchBook, pressureRamp: Bool) -> InkStroke {
        let nib = settings.nib
        let width = min(35, max(2, settings.width * 42))
        var stroke = InkStroke(nib: nib, color: Pigment(0xF7F7FA), diameter: width,
                               flow: settings.flow, erase: false, points: [], seed: 6229)
        var motion = StrokeMotion()
        for index in 0...100 {
            let phase = Double(index) / 100
            let x = 19 + phase * 272
            let y = (pressureRamp ? 24.0 : 61.0) + sin(phase * 2 * .pi) * 8
            let force = pressureRamp ? 0.14 + 0.86 * sin(phase * .pi) : 1
            let time = pressureRamp ? phase * 5 : phase * 0.18
            let response = motion.force(x: x, y: y, time: time, pressure: force,
                                        tip: nib, dynamics: settings.dynamics)
            stroke.append(InkPoint(x: x, y: y, force: response),
                          smoothing: settings.smoothing, final: index == 100)
        }
        return stroke
    }
}

/// Samples are measured in view points per second so the same hand motion
/// has the same response at every document zoom and pixel density.
struct StrokeMotion {
    private var previous: (Double,Double,Double)?
    private var speed = 0.0

    mutating func force(x: Double,y: Double,time: Double,pressure: Double,tip: Nib,
                        dynamics: BrushDynamics = BrushDynamics()) -> Double {
        defer { previous = (x,y,time) }
        let value = dynamics.weight(pressure)
        if let (px,py,stamp) = previous, time > stamp {
            let delta = time-stamp
            let velocity = min(3600,hypot(x-px,y-py)/max(0.001,delta))
            let factor = 1-exp(-delta/0.022)
            speed += (velocity-speed)*factor
        }
        return max(0.08, value * (1 - dynamics.reduction(at: speed, tip: tip)))
    }
}

extension StudioShelf {
    func neighbor(of id:UUID,by delta:Int) -> UUID? {
        guard let entry = works.first(where:{ $0.id == id }) else { return nil }
        let cohort = works.filter { $0.stack == entry.stack }
        guard let index = cohort.firstIndex(where:{ $0.id == id }),cohort.indices.contains(index+delta) else { return nil }
        return cohort[index+delta].id
    }

    @discardableResult
    mutating func move(_ id:UUID,onto target:UUID) -> Bool {
        guard id != target,let start = works.firstIndex(where:{ $0.id == id }),
              let end = works.firstIndex(where:{ $0.id == target }),
              works[start].stack == works[end].stack else { return false }
        let entry = works.remove(at:start)
        works.insert(entry,at:end)
        return true
    }
}
