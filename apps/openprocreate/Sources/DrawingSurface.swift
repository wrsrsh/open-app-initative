import SwiftUI
import UIKit

struct PaintCanvas: UIViewRepresentable {
    let session: CanvasSession

    func makeUIView(context: Context) -> DrawingSurface { DrawingSurface(frame:.zero) }
    func updateUIView(_ view: DrawingSurface, context: Context) {
        view.update(session,art:session.art,tool:session.tool,prefs:session.tools,
                    fitTick:session.fitTick,selection:session.selection,pose:session.pose,tone:session.tone)
    }
}

final class DrawingSurface: UIView, UIGestureRecognizerDelegate {
    private weak var session: CanvasSession?
    private var art: Artwork?
    private var tool = PaintTool.brush
    private var prefs = SwatchBook()
    private var layerImages: [UUID: UIImage] = [:]
    private var tonedImage: UIImage?
    private var stroke: InkStroke?
    private var start: CGPoint?
    private var finger: UITouch?
    private var lastMove: TimeInterval = 0
    private var motion = StrokeMotion()
    private var pickerImage: UIImage?
    private var sample: Pigment?
    private var cursor: CGPoint?
    private var fitTick = -1
    private var zoom: CGFloat = 1
    private var rotation: CGFloat = 0
    private var shift: CGPoint = .zero
    private var selection: CGRect?
    private var pose = LayerPose()
    private var poseStart = LayerPose()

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
        let pinch = UIPinchGestureRecognizer(target:self,action:#selector(magnify))
        let twist = UIRotationGestureRecognizer(target:self,action:#selector(rotate))
        let pan = UIPanGestureRecognizer(target:self,action:#selector(panCanvas))
        pan.minimumNumberOfTouches = 2
        for gesture in [pinch as UIGestureRecognizer,twist,pan] {
            gesture.delegate = self
            addGestureRecognizer(gesture)
        }
        for count in 2...4 {
            let tap = UITapGestureRecognizer(target:self,action:#selector(multiTap))
            tap.numberOfTouchesRequired = count
            addGestureRecognizer(tap)
        }
    }
    required init?(coder: NSCoder) { nil }

    func update(_ session: CanvasSession, art: Artwork, tool: PaintTool, prefs: SwatchBook,
                fitTick: Int, selection: CGRect?, pose: LayerPose, tone: ToneAdjustment) {
        self.session = session
        let geometryChanged = self.art?.size != art.size
        if self.fitTick != fitTick || geometryChanged {
            self.fitTick = fitTick
            zoom = 1; rotation = 0; shift = .zero
        }
        var next: [UUID:UIImage] = [:]
        for layer in art.layers where layer.visible {
            let before = self.art?.layers.first { $0.id == layer.id }
            if !geometryChanged, let cached = layerImages[layer.id], before == layer { next[layer.id] = cached }
            else {
                next[layer.id] = PaintRenderer.layer(layer,in:art,scale:art.previewScale)
            }
        }
        layerImages = next
        if tone != ToneAdjustment(), let input = layerImages[art.selected] {
            tonedImage = PaintRenderer.adjusted(input,by:tone)
        } else { tonedImage = nil }
        self.art = art
        self.tool = tool
        self.prefs = prefs
        self.selection = selection
        self.pose = pose
        accessibilityValue = "\(art.layers.count) layers, \(art.strokeCount) strokes, \(tool.rawValue)"
        setNeedsDisplay()
    }

    private var mapping: CGAffineTransform {
        guard let art else { return .identity }
        let fit = min(bounds.width/art.size.width,bounds.height/art.size.height)
        return CGAffineTransform(translationX:bounds.midX+shift.x,y:bounds.midY+shift.y)
            .rotated(by:rotation).scaledBy(x:fit*zoom,y:fit*zoom)
            .translatedBy(x:-art.size.width/2,y:-art.size.height/2)
    }

    private func keepVisible() {
        guard let art else { return }
        let page = art.bounds.applying(mapping)
        let margin: CGFloat = 65
        if page.maxX < margin { shift.x += margin-page.maxX }
        if page.maxY < margin { shift.y += margin-page.maxY }
        if page.minX > bounds.maxX-margin { shift.x -= page.minX-bounds.maxX+margin }
        if page.minY > bounds.maxY-margin { shift.y -= page.minY-bounds.maxY+margin }
    }

    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer,
                           shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer) -> Bool {
        !(gestureRecognizer is UITapGestureRecognizer || otherGestureRecognizer is UITapGestureRecognizer)
    }

    @objc private func magnify(_ recognizer: UIPinchGestureRecognizer) {
        cancelTouch()
        let location = recognizer.location(in:self)
        let anchored = location.applying(mapping.inverted())
        zoom = min(14,max(0.16,zoom*recognizer.scale))
        recognizer.scale = 1
        let moved = anchored.applying(mapping)
        shift.x += location.x-moved.x
        shift.y += location.y-moved.y
        keepVisible()
        setNeedsDisplay()
    }

    @objc private func rotate(_ recognizer: UIRotationGestureRecognizer) {
        cancelTouch()
        rotation += recognizer.rotation
        recognizer.rotation = 0
        if recognizer.state == .ended && abs(rotation.truncatingRemainder(dividingBy:2 * .pi)) < 0.045 { rotation = 0 }
        setNeedsDisplay()
    }

    @objc private func panCanvas(_ recognizer: UIPanGestureRecognizer) {
        cancelTouch()
        let delta = recognizer.translation(in:self)
        shift.x += delta.x
        shift.y += delta.y
        recognizer.setTranslation(.zero,in:self)
        keepVisible()
        setNeedsDisplay()
    }

    @objc private func multiTap(_ recognizer: UITapGestureRecognizer) {
        cancelTouch()
        switch recognizer.numberOfTouchesRequired {
        case 2: session?.undo()
        case 3: session?.redo()
        case 4: session?.fullScreen.toggle()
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
            if active, pose != LayerPose() {
                bitmap = PaintRenderer.transformed(bitmap,pose:pose,in:art.bounds,selection:selection)
            }
            if active, let stroke {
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
        if tool == .select || tool == .transform {
            let selected = selection ?? art.bounds
            let area = selected.applying(pose.transform(in:selected)).applying(transform)
            ctx.saveGState()
            ctx.setStrokeColor(UIColor.white.cgColor)
            ctx.setLineWidth(2)
            ctx.stroke(area)
            ctx.setLineDash(phase:0,lengths:[5,5])
            ctx.setStrokeColor(UIColor.black.cgColor)
            ctx.stroke(area)
            ctx.setFillColor(UIColor.systemBlue.cgColor)
            for x in [area.minX,area.maxX] {
                for y in [area.minY,area.maxY] {
                    ctx.fillEllipse(in:CGRect(x:x-5,y:y-5,width:10,height:10))
                }
            }
            ctx.restoreGState()
        }
        if let sample, let cursor {
            let center = cursor.applying(transform)
            let circle = CGRect(x:center.x-34,y:center.y-65,width:68,height:68)
            ctx.setFillColor(sample.uiColor.cgColor)
            ctx.fillEllipse(in:circle)
            ctx.setStrokeColor(UIColor.white.cgColor)
            ctx.setLineWidth(4)
            ctx.strokeEllipse(in:circle)
        }
    }

    private func inkPoint(_ touch: UITouch) -> InkPoint {
        let location = touch.preciseLocation(in:self).applying(mapping.inverted())
        var pressure = 1.0
        if touch.type == .pencil && touch.maximumPossibleForce > 0 {
            pressure = 0.14+min(1.0,Double(touch.force/touch.maximumPossibleForce)*1.4)*0.86
        }
        let local = touch.preciseLocation(in:self)
        let response = motion.force(x:local.x,y:local.y,time:touch.timestamp,pressure:pressure,tip:prefs.nib)
        return InkPoint(x:location.x,y:location.y,force:response)
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let art, let session, let touch = touches.first else { return }
        guard touches.count == 1, finger == nil else { cancelTouch(); return }
        motion = StrokeMotion()
        let pt = inkPoint(touch)
        guard art.bounds.contains(pt.cg) else { return }
        if [.brush,.eraser,.smudge,.drop].contains(tool) && !session.editable() { return }
        if [.brush,.eraser,.smudge].contains(tool) && prefs.pencilOnly && touch.type != .pencil {
            session.tell("Pencil only is enabled in Preferences")
            return
        }
        finger = touch
        start = pt.cg
        lastMove = touch.timestamp
        switch tool {
        case .select: selection = CGRect(origin:pt.cg,size:.zero)
        case .transform: poseStart = pose
        case .sample:
            pickerImage = PaintRenderer.composite(art,maxEdge:1800)
            cursor = pt.cg
            if let pickerImage { sample = PaintRenderer.sample(pickerImage,at:pt.cg) }
        case .drop: break
        default:
            stroke = InkStroke(nib:prefs.nib,color:prefs.color,diameter:session.diameter,flow:prefs.flow,
                               erase:tool == .eraser,points:[pt])
        }
        setNeedsDisplay()
    }

    private func move(_ touch: UITouch, final: Bool) {
        guard let start, let art else { return }
        let point = inkPoint(touch)
        switch tool {
        case .select:
            let area = CGRect(x:start.x,y:start.y,width:point.x-start.x,height:point.y-start.y)
            selection = area.standardized.intersection(art.bounds)
        case .transform:
            pose.translation = CGSize(width:poseStart.translation.width+point.x-start.x,
                                      height:poseStart.translation.height+point.y-start.y)
        case .sample:
            cursor = point.cg
            if let pickerImage { sample = PaintRenderer.sample(pickerImage,at:point.cg) }
        case .drop: break
        default: stroke?.append(point,smoothing:prefs.smoothing,final:final)
        }
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let finger, touches.contains(finger) else { return }
        for sample in event?.coalescedTouches(for:finger) ?? [finger] { move(sample,final:false) }
        lastMove = finger.timestamp
        setNeedsDisplay()
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let finger, touches.contains(finger), let session else { return }
        move(finger,final:true)
        switch tool {
        case .sample:
            if let sample { session.tools.remember(sample) }
            session.tool = .brush
        case .drop: session.fill(at:inkPoint(finger).cg)
        case .select:
            if let selection, selection.width > 1, selection.height > 1 { session.selection = selection }
            else { session.selection = nil }
        case .transform: session.pose = pose
        default:
            if var stroke {
                if finger.timestamp-lastMove > 0.42 && tool == .brush { stroke.straighten() }
                session.stroke(stroke)
            }
        }
        cancelTouch()
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) { cancelTouch() }

    private func cancelTouch() {
        stroke = nil; start = nil; finger = nil
        sample = nil; pickerImage = nil; cursor = nil
        selection = session?.selection
        pose = session?.pose ?? LayerPose()
        setNeedsDisplay()
    }
}
