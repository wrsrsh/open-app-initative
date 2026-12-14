import SwiftUI

/// The swatch lives in SwiftUI, while the canvas owns the transform used for
/// drawing. Convert the active contact through that same transform before
/// choosing a seed pixel. Dragging away from the page cancels a pending drop.
@MainActor
@Observable
final class ColorDropTarget {
    @ObservationIgnored weak var surface: DrawingSurface?
    @ObservationIgnored private var work: Task<Void,Never>?
    private(set) var cursor: CGPoint?
    private(set) var seed: CGPoint?
    private(set) var tuning: ThresholdDrag?
    private(set) var amount = 0
    private var waiting: CGPoint?
    private var layer: UUID?
    private var lastRelease = Date.distantPast
    var canOpenPicker: Bool { cursor == nil && Date().timeIntervalSince(lastRelease) > 0.12 }

    func move(_ position: CGPoint, session: CanvasSession) {
        guard let surface else { return }
        if cursor == nil {
            guard !session.editingTone, session.tool != .transform, session.tool != .select else {
                session.tell("Finish editing before filling a region")
                return
            }
            guard session.editable() else { return }
            session.panel = nil
            layer = session.art.selected
            amount = session.tools.dropTolerance
        }
        guard session.art.selected == layer else { cancel(); return }
        cursor = position
        if let tuning {
            let next = tuning.tolerance(at:position)
            if next != amount {
                amount = next
                surface.previewFill(tolerance:next)
            }
            return
        }
        seed = surface.documentTarget(position)
        if let waiting, seed != nil, hypot(position.x-waiting.x,position.y-waiting.y) < 5 { return }
        work?.cancel()
        guard seed != nil else { waiting = nil; return }
        waiting = position
        work = Task { @MainActor [weak self] in
            do { try await Task.sleep(for:.milliseconds(375)) } catch { return }
            guard let self, let point = self.seed, let cursor = self.cursor, let surface = self.surface else { return }
            self.tuning = ThresholdDrag(origin:cursor,initial:self.amount,width:surface.bounds.width)
            surface.previewFill(tolerance:self.amount,at:point)
        }
    }

    func end(_ position: CGPoint, session: CanvasSession) {
        guard cursor != nil else { return }
        move(position,session:session)
        defer { cancel() }
        guard let surface, let seed, layer == session.art.selected,
              surface.bounds.contains(position), session.editable() else { return }
        session.tools.dropTolerance = amount
        session.tools.remember(session.tools.color)
        session.fill(at:seed)
        session.save()
    }

    func cancel() {
        work?.cancel()
        work = nil
        if cursor != nil { lastRelease = .now }
        cursor = nil
        seed = nil
        waiting = nil
        tuning = nil
        layer = nil
        surface?.clearFillPreview()
    }
}

struct ColorDropSwatch: View {
    let session: CanvasSession
    let target: ColorDropTarget
    let iconSize: CGFloat
    let side: CGFloat
    let barHeight: CGFloat
    @GestureState private var dragging = false

    private func position(_ point: CGPoint) -> CGPoint { CGPoint(x:point.x,y:point.y-barHeight) }

    var body: some View {
        Button {
            if target.canOpenPicker { session.toggle(.colors) }
        } label: {
            Circle().fill(session.tools.color.color)
                .overlay(Circle().stroke(.white.opacity(0.2),lineWidth:1))
                .frame(width:iconSize+5,height:iconSize+5).frame(width:side,height:44).contentShape(Rectangle())
        }
        .accessibilityLabel("Colors").accessibilityIdentifier("desk-colors")
        .accessibilityHint("Tap to open Colors, or drag onto a region to fill it.")
        .simultaneousGesture(DragGesture(minimumDistance:7,coordinateSpace:.named("paintingDesk"))
            .updating($dragging) { _,value,_ in value = true }
            .onChanged { target.move(position($0.location),session:session) }
            .onEnded { target.end(position($0.location),session:session) })
        .onChange(of:dragging) { _,active in if !active && target.cursor != nil { target.cancel() } }
        .onDisappear { target.cancel() }
    }
}

struct DropFeedback: View {
    let target: ColorDropTarget
    let pigment: Pigment

    var body: some View {
        GeometryReader { area in
            if let tuning = target.tuning {
                VStack(spacing:8) {
                    Rectangle().fill(.blue)
                        .frame(width:area.size.width*Double(target.amount)/255,height:4)
                        .frame(maxWidth:.infinity,alignment:.leading)
                        .background(.white.opacity(0.14))
                    Text("Threshold \(Int((Double(target.amount)/2.55).rounded()))%")
                        .font(.footnote.weight(.semibold)).monospacedDigit()
                        .padding(.horizontal,14).padding(.vertical,7)
                        .background(.black.opacity(0.81),in:Capsule())
                }
                Circle().stroke(.white,lineWidth:1.8)
                    .frame(width:18,height:18)
                    .shadow(color:.black,radius:1).position(tuning.origin)
            } else if let cursor = target.cursor {
                Circle().fill(pigment.color)
                    .overlay(Circle().stroke(.white,lineWidth:2.3))
                    .frame(width:34,height:34)
                    .shadow(color:.black.opacity(0.42),radius:5,y:3)
                    .opacity(target.seed == nil ? 0.54 : 1)
                    .position(x:cursor.x,y:cursor.y-23)
            }
        }
        .allowsHitTesting(false)
    }
}
