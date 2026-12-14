import SwiftUI
import UIKit

struct PaintCanvas: UIViewRepresentable {
    let session: CanvasSession
    let dropTarget: ColorDropTarget

    var practice = false

    func makeUIView(context: Context) -> DrawingSurface {
        let surface = DrawingSurface(frame:.zero)
        if practice {
            surface.practiceMode = true
            surface.accessibilityIdentifier = "brush-practice"
            surface.accessibilityLabel = "Drawing Pad"
        }
        return surface
    }
    func updateUIView(_ view: DrawingSurface, context: Context) {
        dropTarget.surface = view
        view.update(session,art:session.previewArt,tool:session.tool,prefs:session.tools,
                    fitTick:session.fitTick,selection:session.selection,pose:session.pose,tone:session.previewTone)
    }
}

final class DrawingSurface: UIView, UIGestureRecognizerDelegate, UIPencilInteractionDelegate {
    var practiceMode = false
    private weak var session: CanvasSession?
    private var art: Artwork?
    private var tool = PaintTool.brush
    private var prefs = SwatchBook()
    private var layerImages: [UUID: UIImage] = [:]
    private var tonedImage: UIImage?
    private var lastTone = ToneAdjustment()
    private var fillPreview: UIImage?
    private var flood: FloodPreview?
    private var stroke: InkStroke?
    private var start: CGPoint?
    private var finger: UITouch?
    private var holdTask: Task<Void,Never>?
    private var restingAt: CGPoint?
    private var assisted: StrokeAssist?
    private var constrained = false
    private var sampling = false
    private var hasDrawn = false
    private var motion = StrokeMotion()
    private var predictions: [InkPoint] = []
    private var pickerImage: UIImage?
    private var sample: Pigment?
    private var cursor: CGPoint?
    private var fitTick = -1
    private var viewport = CanvasViewport()
    private var navigation: Navigation?
    private var navigating = false
    private var repeatHistory: Task<Void,Never>?

    private struct Navigation {
        let first: UITouch
        let second: UITouch
        let pose: CanvasViewport
        let contacts: CanvasViewport.Pair
        let time: TimeInterval

        @MainActor func current(in view: UIView) -> CanvasViewport.Pair {
            .init(a: first.preciseLocation(in: view), b: second.preciseLocation(in: view))
        }
    }
    private var selection: CGRect?
    private var pose = LayerPose()
    private var dragFrame: TransformFrame?
    private var grip = TransformFrame.Grip.move

    override init(frame: CGRect) {
        super.init(frame:frame)
        isMultipleTouchEnabled = true
        isOpaque = false
        backgroundColor = .clear
        contentMode = .redraw
        isAccessibilityElement = true
        accessibilityLabel = "Drawing canvas"
        accessibilityIdentifier = "paint-canvas"
        accessibilityTraits = .allowsDirectInteraction
        addInteraction(UIPencilInteraction(delegate:self))
        for count in 2...4 {
            let tap = UITapGestureRecognizer(target:self,action:#selector(multiTap))
            tap.numberOfTouchesRequired = count
            register(tap)
            if count < 4 {
                let hold = UILongPressGestureRecognizer(target:self,action:#selector(holdHistory))
                hold.numberOfTouchesRequired = count
                hold.minimumPressDuration = 0.52
                hold.allowableMovement = 5
                register(hold)
            }
        }
    }
    required init?(coder: NSCoder) { nil }

    func update(_ session: CanvasSession, art: Artwork, tool: PaintTool, prefs: SwatchBook,
                fitTick: Int, selection: CGRect?, pose: LayerPose, tone: ToneAdjustment) {
        if finger != nil, session.editingTone || self.tool != tool ||
            self.art?.selected != art.selected || self.art?.id != art.id {
            cancelTouch()
        }
        self.session = session
        let geometryChanged = self.art?.size != art.size
        if self.fitTick != fitTick || geometryChanged {
            self.fitTick = fitTick
            navigation = nil
            viewport = CanvasViewport()
        }
        var next: [UUID:UIImage] = [:]
        for layer in art.layers where layer.visible {
            let before = self.art?.layers.first { $0.id == layer.id }
            if !geometryChanged, let cached = layerImages[layer.id], before?.samePixels(as:layer) == true { next[layer.id] = cached }
            else {
                next[layer.id] = PaintRenderer.layer(layer,in:art,scale:art.previewScale)
            }
        }
        if tone != ToneAdjustment(), let input = next[art.selected] {
            if input !== layerImages[art.selected] || self.selection != selection || lastTone != tone {
                tonedImage = PaintRenderer.adjusted(input, by: tone, selection: selection, canvas: art.size)
            }
        } else { tonedImage = nil }
        lastTone = tone
        layerImages = next
        self.art = art
        self.tool = tool
        self.prefs = prefs
        self.selection = selection
        self.pose = pose
        describeCanvas()
        setNeedsDisplay()
    }

    func pencilInteraction(_ interaction: UIPencilInteraction, didReceiveTap tap: UIPencilInteraction.Tap) {
        pencilShortcut(UIPencilInteraction.preferredTapAction)
    }

    func pencilInteraction(_ interaction: UIPencilInteraction, didReceiveSqueeze squeeze: UIPencilInteraction.Squeeze) {
        if squeeze.phase == .ended { pencilShortcut(UIPencilInteraction.preferredSqueezeAction) }
    }

    private func pencilShortcut(_ action: UIPencilPreferredAction) {
        guard !practiceMode, action != .ignore, action != .runSystemShortcut else { return }
        guard finger == nil, navigation == nil else { return }
        session?.pencilAction(action)
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        guard window == nil else { return }
        cancelTouch()
        navigation = nil
        repeatHistory?.cancel()
    }

    private func register(_ gesture: UIGestureRecognizer) {
        gesture.allowedTouchTypes = [NSNumber(value: UITouch.TouchType.direct.rawValue)]
        gesture.delaysTouchesEnded = false
        gesture.cancelsTouchesInView = false
        gesture.delegate = self
        addGestureRecognizer(gesture)
    }

    override func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
        !navigating && finger?.type != .pencil
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        if let art { viewport.keepVisible(page:art.size,in:bounds) }
    }

    private var mapping: CGAffineTransform {
        guard let art else { return .identity }
        let center = viewport.center(in:bounds)
        let scale = viewport.scale(page:art.size,in:bounds)
        return CGAffineTransform(translationX:center.x,y:center.y)
            .rotated(by:viewport.angle).scaledBy(x:scale,y:scale)
            .translatedBy(x:-art.size.width/2,y:-art.size.height/2)
    }

    private func describeCanvas() {
        guard let art else { return }
        let magnification = Int((viewport.zoom * 100).rounded())
        let degrees = Int((viewport.angle * 180 / .pi).rounded())
        accessibilityValue = "\(art.layers.count) layers, \(art.strokeCount) strokes, \(tool.rawValue), " +
            "\(magnification)% zoom, \(degrees)° rotation, \(prefs.color.hex)"
    }

    /// Follow the same two touches for the whole interaction. The initial
    /// contact locations identify which two artwork points stay under them.
    private func beginNavigation(_ a: UITouch,_ b: UITouch) {
        cancelTouch()
        let contacts = CanvasViewport.Pair(a:a.preciseLocation(in:self),b:b.preciseLocation(in:self))
        navigation = Navigation(first:a,second:b,pose:viewport,contacts:contacts,time:max(a.timestamp,b.timestamp))
    }

    private func moveNavigation(_ touches: Set<UITouch>, ending: Bool) {
        guard let nav = navigation, let art,
              touches.contains(nav.first) || touches.contains(nav.second) else { return }
        let pair = nav.current(in:self)
        defer { if ending { navigation = nil } }
        if !navigating {
            let a = hypot(pair.a.x-nav.contacts.a.x,pair.a.y-nav.contacts.a.y)
            let b = hypot(pair.b.x-nav.contacts.b.x,pair.b.y-nav.contacts.b.y)
            guard max(a,b) > 5 else { return }
            navigating = true
        }
        let elapsed = max(nav.first.timestamp,nav.second.timestamp)-nav.time
        viewport = nav.pose.moving(nav.contacts,to:pair,page:art.size,in:bounds,ending:ending,duration:elapsed)
        if ending {
            describeCanvas()
            if viewport == CanvasViewport(), nav.pose != viewport { session?.tell("Fit to screen") }
        }
        setNeedsDisplay()
    }

    @objc private func holdHistory(_ recognizer: UILongPressGestureRecognizer) {
        repeatHistory?.cancel()
        repeatHistory = nil
        guard recognizer.state == .began, !navigating, finger?.type != .pencil else { return }
        navigation = nil
        cancelTouch()
        let backwards = recognizer.numberOfTouchesRequired == 2
        repeatHistory = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                guard let session = self?.session, self?.window != nil,
                      (backwards ? session.history.canUndo : session.history.canRedo) else { return }
                if backwards { session.undo() } else { session.redo() }
                do { try await Task.sleep(for:.milliseconds(140)) } catch { return }
            }
        }
    }

    @objc private func multiTap(_ recognizer: UITapGestureRecognizer) {
        guard !navigating, finger?.type != .pencil else { return }
        navigation = nil
        cancelTouch()
        switch recognizer.numberOfTouchesRequired {
        case 2: session?.undo()
        case 3: session?.redo()
        case 4: if !practiceMode { session?.fullScreen.toggle() }
        default: break
        }
    }

    override func draw(_ rect: CGRect) {
        guard let art, let ctx = UIGraphicsGetCurrentContext() else { return }
        let transform = mapping
        let scale = max(0.001,hypot(transform.a,transform.b))
        ctx.saveGState()
        ctx.concatenate(transform)
        ctx.saveGState()
        ctx.setShadow(offset:CGSize(width:1,height:2),blur:14,color:UIColor.black.withAlphaComponent(0.6).cgColor)
        ctx.setFillColor((art.paper?.uiColor ?? UIColor(white:0.49,alpha:1)).cgColor)
        ctx.fill(art.bounds)
        ctx.restoreGState()
        ctx.clip(to:art.bounds)
        if art.paper == nil {
            let cell = 13/scale
            ctx.setFillColor(UIColor(white:0.63,alpha:1).cgColor)
            let visible = bounds.applying(transform.inverted()).intersection(art.bounds)
            if !visible.isNull {
                let x0 = Int(floor(visible.minX/cell)), y0 = Int(floor(visible.minY/cell))
                for y in y0...Int(ceil(visible.maxY/cell)) {
                    for x in x0...Int(ceil(visible.maxX/cell)) where (x+y)%2 == 0 {
                        ctx.fill(CGRect(x:CGFloat(x)*cell,y:CGFloat(y)*cell,width:cell,height:cell))
                    }
                }
            }
        }
        for item in art.layers where item.visible {
            guard var bitmap = layerImages[item.id] else { continue }
            let active = item.id == art.selected
            if active, let tonedImage { bitmap = tonedImage }
            if active, let fillPreview { bitmap = fillPreview }
            if active, pose != LayerPose() {
                bitmap = PaintRenderer.transformed(bitmap,pose:pose,in:art.bounds,selection:selection)
            }
            if active, let confirmed = stroke {
                let stroke = confirmed.preview(with:predictions,smoothing:prefs.smoothing)
                if tool == .smudge {
                    let smudge = PaintRenderer.smear(bitmap,stroke:stroke,rect:art.bounds)
                    smudge.draw(in:art.bounds,blendMode:item.mode.cgMode,alpha:item.opacity)
                } else {
                    ctx.saveGState()
                    ctx.setBlendMode(item.mode.cgMode)
                    ctx.setAlpha(item.opacity)
                    ctx.beginTransparencyLayer(auxiliaryInfo:nil)
                    bitmap.draw(in:art.bounds)
                    PaintRenderer.draw(stroke,in:ctx)
                    ctx.endTransparencyLayer()
                    ctx.restoreGState()
                }
            } else { bitmap.draw(in:art.bounds,blendMode:item.mode.cgMode,alpha:item.opacity) }
        }
        if prefs.showGrid {
            let spacing = max(art.size.width,art.size.height)/16
            ctx.setStrokeColor(UIColor.gray.withAlphaComponent(0.54).cgColor)
            ctx.setLineWidth(0.8/scale)
            for i in 1...16 {
                let n = CGFloat(i)*spacing
                ctx.move(to:CGPoint(x:n,y:0))
                ctx.addLine(to:CGPoint(x:n,y:art.size.height))
                ctx.move(to:CGPoint(x:0,y:n))
                ctx.addLine(to:CGPoint(x:art.size.width,y:n))
            }
            ctx.strokePath()
        }
        ctx.restoreGState()
        if tool == .transform || (tool == .select && selection != nil) {
            let area = selection ?? art.bounds
            if area.width > 1 && area.height > 1 {
                let frame = TransformFrame(area:area,pose:pose,displayScale:scale)
                let corners = frame.corners.map { $0.applying(transform) }
                let turn = frame.rotationHandle.applying(transform)
                let top = frame.top.applying(transform)
                ctx.saveGState()
                ctx.setLineJoin(.round)
                func outline(_ color: UIColor, width: CGFloat) {
                    ctx.setStrokeColor(color.cgColor)
                    ctx.setLineWidth(width)
                    ctx.move(to:corners[0])
                    for vertex in corners.dropFirst() { ctx.addLine(to:vertex) }
                    ctx.closePath()
                    if tool == .transform { ctx.move(to:top); ctx.addLine(to:turn) }
                    ctx.strokePath()
                }
                outline(.white,width:2.5)
                ctx.setLineDash(phase:0,lengths:[5,5])
                outline(.black,width:1.2)
                ctx.setLineDash(phase:0,lengths:[])
                func grip(_ point: CGPoint, tint: UIColor, radius: CGFloat) {
                    let dot = CGRect(x:point.x-radius,y:point.y-radius,width:2*radius,height:2*radius)
                    ctx.setFillColor(tint.cgColor)
                    ctx.fillEllipse(in:dot)
                    ctx.setStrokeColor(UIColor.white.cgColor)
                    ctx.setLineWidth(1.4)
                    ctx.strokeEllipse(in:dot)
                }
                for vertex in corners { grip(vertex,tint:.systemBlue,radius:5.5) }
                if tool == .transform { grip(turn,tint:.systemGreen,radius:6.5) }
                ctx.restoreGState()
            }
        }
        if sampling, let cursor {
            let target = cursor.applying(transform)
            let x = min(bounds.maxX-45,max(bounds.minX+45,target.x))
            let y = target.y < bounds.minY+105 ? target.y+69 : target.y-69
            let ring = CGRect(x:x-39,y:y-39,width:78,height:78)
            ctx.saveGState()
            ctx.setShadow(offset:CGSize(width:0,height:2),blur:6,color:UIColor.black.withAlphaComponent(0.6).cgColor)
            ctx.setFillColor(UIColor.white.cgColor)
            ctx.fillEllipse(in:ring.insetBy(dx:-3,dy:-3))
            ctx.restoreGState()
            ctx.saveGState()
            ctx.addEllipse(in:ring)
            ctx.clip()
            ctx.setFillColor((sample?.uiColor ?? .systemGray).cgColor)
            ctx.fill(ring)
            ctx.setFillColor(prefs.color.uiColor.cgColor)
            ctx.fill(CGRect(x:ring.minX,y:y,width:ring.width,height:ring.height/2))
            ctx.setFillColor(UIColor.white.cgColor)
            ctx.fill(CGRect(x:ring.minX,y:y-0.75,width:ring.width,height:1.5))
            ctx.restoreGState()
            let spot = CGRect(x:target.x-6,y:target.y-6,width:12,height:12)
            ctx.setStrokeColor(UIColor.black.cgColor)
            ctx.setLineWidth(3)
            ctx.strokeEllipse(in:spot)
            ctx.setStrokeColor(UIColor.white.cgColor)
            ctx.setLineWidth(1.5)
            ctx.strokeEllipse(in:spot)
        }
    }

    private func inkPoint(_ touch: UITouch) -> InkPoint {
        let local = touch.preciseLocation(in:self)
        let location = viewport.documentPoint(at:local,page:art?.size ?? .zero,in:bounds)
        let stylus = touch.type == .pencil
        let pressure = stylus ? PencilTip.pressure(force:touch.force,maximum:touch.maximumPossibleForce) : 1
        let response = motion.force(x:local.x,y:local.y,time:touch.timestamp,pressure:pressure,
                                    tip:prefs.nib,dynamics:prefs.dynamics)
        let width = stylus ? PencilTip.width(response,altitude:touch.altitudeAngle,tip:prefs.nib) : response
        return InkPoint(x:location.x,y:location.y,force:width)
    }

    private func watchForHold(_ touch: UITouch) {
        guard !practiceMode, tool == .brush, assisted == nil, !sampling else { return }
        let position = touch.preciseLocation(in:self)
        if let restingAt, hypot(position.x-restingAt.x,position.y-restingAt.y) < 3 { return }
        if restingAt != nil { hasDrawn = true }
        restingAt = position
        holdTask?.cancel()
        holdTask = Task { @MainActor [weak self] in
            do { try await Task.sleep(for:.milliseconds(455)) } catch { return }
            self?.recognizeHold()
        }
    }

    private func recognizeHold() {
        guard let finger, let art, let points = stroke?.points, let point = points.last,
              navigation == nil, window != nil else { return }
        predictions.removeAll(keepingCapacity:true)
        if !hasDrawn, finger.type == .direct {
            stroke = nil
            beginSampling(art,at:point.cg)
        } else if let result = StrokeAssist.recognize(points,scale:viewport.scale(page:art.size,in:bounds)) {
            assisted = result
            stroke?.points = result.path
            session?.tell(result.kind.rawValue + " created")
        }
        setNeedsDisplay()
    }

    func documentTarget(_ point: CGPoint) -> CGPoint? {
        guard let art, finger == nil, navigation == nil, bounds.contains(point) else { return nil }
        let position = viewport.documentPoint(at:point,page:art.size,in:bounds)
        return art.bounds.contains(position) ? position : nil
    }

    func previewFill(tolerance: Int, at position: CGPoint? = nil) {
        if let position, let art, let bitmap = layerImages[art.selected] {
            flood = PaintRenderer.fillPreview(prefs.color,at:position,in:bitmap,page:art.size)
        }
        if let flood {
            fillPreview = PaintRenderer.render(flood,tolerance:tolerance)
            setNeedsDisplay()
        }
    }

    func clearFillPreview() {
        guard flood != nil || fillPreview != nil else { return }
        flood = nil
        fillPreview = nil
        setNeedsDisplay()
    }

    private func beginSampling(_ art: Artwork, at position: CGPoint) {
        sampling = true
        pickerImage = PaintRenderer.composite(art)
        sampleColor(at:position)
    }

    private func sampleColor(at point: CGPoint) {
        guard let pickerImage, let art else { return }
        let location = CGPoint(x:max(0,min(art.size.width-0.5,point.x)),
                               y:max(0,min(art.size.height-0.5,point.y)))
        cursor = location
        sample = PaintRenderer.sample(pickerImage,at:location)
    }

    private func finishSampling() {
        if let sample {
            session?.tools.remember(sample)
            session?.save()
            session?.tell("#" + sample.hex)
        } else {
            session?.tell("No color at this point")
        }
        if tool == .sample { session?.tool = .brush }
        cancelTouch()
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let art, let session, flood == nil else { return }
        let active = (event?.allTouches ?? touches).filter {
            $0.view === self && $0.phase != .cancelled && $0.phase != .ended
        }
        if let assisted, let finger, touches.contains(where:{ $0.type == .direct && $0 !== finger }) {
            constrained = true
            navigating = true
            stroke?.points = assisted.adjusted(to:inkPoint(finger),constrained:true)
            setNeedsDisplay()
            return
        }
        if active.count == touches.count { navigating = false }
        let touch: UITouch
        if let pencil = touches.first(where: { $0.type == .pencil }) {
            // Give the Pencil priority over a resting hand. Interrupt a
            // provisional finger mark before it reaches the undo stack.
            navigation = nil
            repeatHistory?.cancel()
            cancelTouch()
            touch = pencil
        } else {
            guard finger?.type != .pencil else { return }
            let contacts = Array(active.filter { $0.type == .direct })
            if contacts.count >= 2 {
                if contacts.count == 2 {
                    beginNavigation(contacts[0],contacts[1])
                } else {
                    navigation = nil
                    cancelTouch()
                }
                return
            }
            guard touches.count == 1, finger == nil, let first = touches.first else { return }
            touch = first
        }
        // The second contact can still begin navigation above. A lone
        // finger or Pencil must never paint through the adjustment preview.
        guard !session.editingTone else { return }
        motion = StrokeMotion()
        let pt = inkPoint(touch)
        let frame = TransformFrame(area:selection ?? art.bounds,pose:pose,
                                   displayScale:viewport.scale(page:art.size,in:bounds))
        grip = frame.grip(at:pt.cg,allowTurn:tool == .transform)
        let onHandle = grip != .move && (tool == .transform || (tool == .select && selection != nil))
        guard art.bounds.contains(pt.cg) || onHandle else { return }
        if [.brush,.eraser,.smudge,.drop].contains(tool) && !session.editable() { return }
        if [.brush,.eraser,.smudge].contains(tool) && prefs.pencilOnly && touch.type != .pencil {
            session.tell("Pencil only is enabled in Preferences")
            return
        }
        finger = touch
        start = pt.cg
        switch tool {
        case .select:
            if selection != nil, case .corner(let i) = grip {
                start = frame.corners[(i+2)%4]
            } else { selection = CGRect(origin:pt.cg,size:.zero) }
        case .transform: dragFrame = frame
        case .sample: beginSampling(art,at:pt.cg)
        case .drop: break
        default:
            stroke = InkStroke(nib:prefs.nib,color:prefs.color,diameter:session.diameter,flow:prefs.flow,
                               erase:tool == .eraser,points:[pt])
            watchForHold(touch)
        }
        setNeedsDisplay()
    }

    private func move(_ touch: UITouch, final: Bool) {
        guard let start, let art else { return }
        let point = inkPoint(touch)
        if sampling { sampleColor(at:point.cg); return }
        if let assisted {
            stroke?.points = assisted.adjusted(to:point,constrained:constrained)
            return
        }
        switch tool {
        case .select:
            let area = CGRect(x:start.x,y:start.y,width:point.x-start.x,height:point.y-start.y)
            selection = area.standardized.intersection(art.bounds)
        case .transform:
            if let dragFrame { pose = dragFrame.dragged(grip,from:start,to:point.cg) }
        case .sample,.drop: break
        default: stroke?.append(point,smoothing:prefs.smoothing,final:final)
        }
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        if navigation != nil { moveNavigation(touches,ending:false); return }
        guard let finger, touches.contains(finger) else { return }
        for sample in event?.coalescedTouches(for:finger) ?? [finger] { move(sample,final:false) }
        predictions.removeAll(keepingCapacity:true)
        if finger.type == .pencil, assisted == nil, !sampling, tool == .brush || tool == .eraser,
           let next = event?.predictedTouches(for:finger) {
            // Never feed predicted velocities back into a confirmed mark.
            let confirmed = motion
            predictions = next.prefix(6).map { inkPoint($0) }
            motion = confirmed
        }
        watchForHold(finger)
        setNeedsDisplay()
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        if navigation != nil { moveNavigation(touches,ending:true); return }
        guard let finger, touches.contains(finger), let session else { return }
        move(finger,final:true)
        if sampling { finishSampling(); return }
        switch tool {
        case .sample: break
        case .drop: session.fill(at:inkPoint(finger).cg)
        case .select:
            if let selection, selection.width > 1, selection.height > 1 { session.selection = selection }
            else { session.selection = nil }
        case .transform: session.pose = pose
        default:
            if let stroke { session.stroke(stroke) }
        }
        cancelTouch()
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        if let navigation, touches.contains(navigation.first) || touches.contains(navigation.second) {
            self.navigation = nil
            describeCanvas()
        }
        if let finger, touches.contains(finger) { cancelTouch() }
        repeatHistory?.cancel()
    }

    private func cancelTouch() {
        holdTask?.cancel()
        holdTask = nil; assisted = nil; restingAt = nil
        dragFrame = nil; grip = .move
        sampling = false; hasDrawn = false; constrained = false
        predictions.removeAll(keepingCapacity:true)
        stroke = nil; start = nil; finger = nil
        sample = nil; pickerImage = nil; cursor = nil
        selection = session?.selection
        pose = session?.pose ?? LayerPose()
        setNeedsDisplay()
    }
}
