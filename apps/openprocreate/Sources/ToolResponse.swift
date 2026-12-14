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

/// Samples are measured in view points per second so the same hand motion
/// has the same response at every document zoom and pixel density.
struct StrokeMotion {
    private var previous: (Double,Double,Double)?
    private var speed = 0.0

    mutating func force(x: Double,y: Double,time: Double,pressure: Double,tip: Nib) -> Double {
        defer { previous = (x,y,time) }
        let value = min(1,max(0.08,pressure))
        if let (px,py,stamp) = previous, time > stamp {
            let delta = time-stamp
            let velocity = min(3600,hypot(x-px,y-py)/max(0.001,delta))
            let factor = 1-exp(-delta/0.022)
            speed += (velocity-speed)*factor
        }
        let response: Double = switch tip {
        case .liner: 0.06
        case .studio: 0.28
        case .script: 0.57
        case .pencil: 0.37
        case .wash,.gouache: 0.19
        case .spray,.scatter: 0.10
        }
        let drag = max(0,speed-65)
        return max(0.08,value*(1-response*drag/(drag+490)))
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
