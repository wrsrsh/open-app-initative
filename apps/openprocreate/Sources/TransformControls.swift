import Foundation

struct LayerPose: Equatable {
    var translation: CGSize = .zero
    var scale = 1.0
    var angle = 0.0
    var flipX = false
    var flipY = false

    func position(of point: CGPoint, in area: CGRect) -> CGPoint {
        let radians = CGFloat(angle) * .pi / 180
        let dx = (point.x-area.midX) * CGFloat(scale) * (flipX ? -1 : 1)
        let dy = (point.y-area.midY) * CGFloat(scale) * (flipY ? -1 : 1)
        return CGPoint(x:area.midX + translation.width + dx*cos(radians) - dy*sin(radians),
                       y:area.midY + translation.height + dx*sin(radians) + dy*cos(radians))
    }
}

/// Controls and hit tests use the same document-space positions. The hit
/// radius and stem length are measured in view points at every canvas zoom.
struct TransformFrame {
    enum Grip: Equatable {
        case move
        case corner(Int)
        case turn
    }

    let area: CGRect
    let pose: LayerPose
    let displayScale: CGFloat

    var corners: [CGPoint] {
        [CGPoint(x:area.minX,y:area.minY),CGPoint(x:area.maxX,y:area.minY),
         CGPoint(x:area.maxX,y:area.maxY),CGPoint(x:area.minX,y:area.maxY)]
            .map { pose.position(of:$0,in:area) }
    }

    var center: CGPoint { CGPoint(x:area.midX+pose.translation.width,y:area.midY+pose.translation.height) }
    var top: CGPoint { pose.position(of:CGPoint(x:area.midX,y:area.minY),in:area) }
    var rotationHandle: CGPoint {
        let delta = 33 / max(0.00001,displayScale * CGFloat(pose.scale))
        return pose.position(of:CGPoint(x:area.midX,y:area.minY-delta),in:area)
    }

    func grip(at point: CGPoint, allowTurn: Bool = true) -> Grip {
        func distance(_ node: CGPoint) -> CGFloat { hypot(node.x-point.x,node.y-point.y) * displayScale }
        var grip = Grip.move
        var best: CGFloat = 21
        for (i,p) in corners.enumerated() {
            let d = distance(p)
            if d < best { grip = .corner(i); best = d }
        }
        if allowTurn && distance(rotationHandle) < best { return .turn }
        return grip
    }

    func dragged(_ grip: Grip, from start: CGPoint, to point: CGPoint) -> LayerPose {
        var next = pose
        let dx = point.x-start.x, dy = point.y-start.y
        switch grip {
        case .move:
            next.translation.width += dx
            next.translation.height += dy
        case .turn:
            let u = start.x-center.x, v = start.y-center.y
            let x = point.x-center.x, y = point.y-center.y
            guard hypot(x,y)*displayScale > 2, hypot(u,v)*displayScale > 2 else { return pose }
            let delta = atan2(u*y-v*x,u*x+v*y)
            next.angle = (pose.angle + Double(delta)*180 / .pi).remainder(dividingBy:360)
        case .corner(let i):
            let vertices = corners
            guard vertices.indices.contains(i) else { return pose }
            let opposite = vertices[(i+2)%4]
            let x = vertices[i].x-opposite.x, y = vertices[i].y-opposite.y
            let diagonal = x*x+y*y
            guard diagonal > 0, pose.scale > 0 else { return pose }
            // Project the drag onto the diagonal, keeping the opposite
            // corner fixed even on mirrored or rotated layers.
            let factor = 1 + (dx*x+dy*y)/diagonal
            next.scale = max(0.05,min(3,pose.scale*Double(factor)))
            let fraction = CGFloat(next.scale/pose.scale)/2
            next.translation = CGSize(width:opposite.x+x*fraction-area.midX,
                                      height:opposite.y+y*fraction-area.midY)
        }
        return next
    }
}
