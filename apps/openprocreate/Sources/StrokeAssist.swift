import Foundation

/// Recognition and adjustment stay in document space. A shape becomes a
/// regular editable stroke when the user lifts the Pencil or drawing finger.
struct StrokeAssist {
    enum Kind: String {
        case line = "Line", arc = "Arc", polyline = "Polyline"
        case ellipse = "Ellipse", triangle = "Triangle", rectangle = "Rectangle", quad = "Quadrilateral"
    }

    let kind: Kind
    let pivot: InkPoint
    let handle: InkPoint
    let path: [InkPoint]
    let regular: [InkPoint]

    /// Adjust the fitted path, never the previous frame. Dragging the handle
    /// back to the original point restores the original result exactly.
    func adjusted(to end: InkPoint, constrained: Bool) -> [InkPoint] {
        let original = pivot.distance(handle)
        guard original > 0.0001 else { return path }
        let factor = max(0.01,pivot.distance(end) / original)
        let start = atan2(handle.y-pivot.y,handle.x-pivot.x)
        var rotation = atan2(end.y-pivot.y,end.x-pivot.x) - start
        if constrained {
            let unit = Double.pi / 12
            let offset = kind == .line ? start : 0
            rotation = ((rotation+offset) / unit).rounded() * unit - offset
        }
        let c = cos(rotation) * factor, s = sin(rotation) * factor
        let source = constrained ? regular : path
        if factor == 1 && rotation == 0 { return source }
        return source.map { point in
            let x = point.x - pivot.x, y = point.y - pivot.y
            return InkPoint(x: pivot.x + x*c - y*s, y: pivot.y + x*s + y*c, force: point.force)
        }
    }

    static func recognize(_ input: [InkPoint], scale: Double) -> Self? {
        guard scale.isFinite, scale > 0, input.count > 1,
              let start = input.first, let end = input.last else { return nil }
        let length = zip(input,input.dropFirst()).reduce(0.0) { $0 + $1.0.distance($1.1) }
        guard length.isFinite, length * scale >= 16 else { return nil }
        let points = evenSamples(input,length:length)
        let span = start.distance(end)
        guard span < length * 0.155 else {
            if span > length * 0.85 {
                let offset = points.map { distance($0,start,end) }.max() ?? 0
                if offset < span * 0.088 {
                    return Self(kind:.line,pivot:start,handle:end,path:[start,end],regular:[start,end])
                }
            }
            if let arc = arc(points,length:length) {
                return Self(kind:.arc,pivot:start,handle:end,path:arc,regular:arc)
            }
            let nodes = reduce(points,epsilon:length * 0.038)
            guard (3...9).contains(nodes.count) else { return nil }
            return Self(kind:.polyline,pivot:start,handle:end,path:nodes,regular:nodes)
        }
        guard length * scale >= 44 else { return nil }
        let area = zip(points,points.dropFirst()).reduce(0.0) { sum,pair in
            sum + (pair.0.x-start.x)*(pair.1.y-start.y) - (pair.0.y-start.y)*(pair.1.x-start.x)
        } / 2
        guard abs(area) > 0.012 * length * length else { return nil }
        let center = mean(Array(points.dropLast()))
        let direction = area > 0 ? 1.0 : -1.0
        let a = farthest(points,from:center)
        let b = farthest(points,from:points[a])
        let left = min(a,b), right = max(a,b)
        let diagonal = points[left].distance(points[right])
        guard diagonal > 0, center.distance(end) > diagonal * 0.045 else { return nil }
        // Break a closed contour at opposite extremes. A stroke may start
        // anywhere along a side, so that starting point need not be a corner.
        let front = Array(points[left...right])
        var back = Array(points[right...])
        back.append(contentsOf:points[...left])
        let epsilon = diagonal * 0.05
        let corners = Array(reduce(front,epsilon:epsilon).dropLast()) +
            Array(reduce(back,epsilon:epsilon).dropLast())
        if corners.count == 3 || corners.count == 4 {
            return polygon(corners,end:end,direction:direction)
        }
        return oval(points,center:center,direction:direction)
    }

    private static func evenSamples(_ input: [InkPoint], length: Double) -> [InkPoint] {
        // Uniform arc length avoids bias toward areas where the hand slowed down.
        var points = [input[0]]
        var traversed = 0.0
        let spacing = length / 112
        for (a,b) in zip(input,input.dropFirst()) {
            let gap = a.distance(b)
            guard gap > 0 else { continue }
            while points.count < 112 {
                let next = Double(points.count) * spacing
                if next > traversed + gap { break }
                points.append(a.interpolated(b,max(0,min(1,(next-traversed)/gap))))
            }
            traversed += gap
        }
        points.append(input[input.count-1])
        return points
    }

    private static func mean(_ points: [InkPoint]) -> InkPoint {
        let n = Double(points.count)
        var result = InkPoint(x:0,y:0,force:0)
        for p in points { result.x += p.x/n; result.y += p.y/n; result.force += p.force/n }
        return result
    }

    private static func distance(_ point: InkPoint,_ a: InkPoint,_ b: InkPoint) -> Double {
        let vx = b.x-a.x, vy = b.y-a.y
        let squared = vx*vx + vy*vy
        guard squared > 0 else { return a.distance(point) }
        let projection = ((point.x-a.x)*vx + (point.y-a.y)*vy) / squared
        return point.distance(a.interpolated(b,min(1,max(0,projection))))
    }

    private static func farthest(_ points: [InkPoint], from origin: InkPoint) -> Int {
        points.indices.max { origin.distance(points[$0]) < origin.distance(points[$1]) } ?? 0
    }

    private static func reduce(_ points: [InkPoint], epsilon: Double) -> [InkPoint] {
        guard points.count > 2, let a = points.first, let b = points.last else { return points }
        var largest = epsilon, index = 0
        for i in 1..<(points.count-1) {
            let deviation = distance(points[i],a,b)
            if deviation > largest { index = i; largest = deviation }
        }
        guard index > 0 else { return [a,b] }
        let front = reduce(Array(points[...index]),epsilon:epsilon)
        let back = reduce(Array(points[index...]),epsilon:epsilon)
        return Array(front.dropLast()) + back
    }

    private static func arc(_ points: [InkPoint], length: Double) -> [InkPoint]? {
        let a = points[0], b = points[points.count/2], c = points[points.count-1]
        let bx = b.x-a.x, by = b.y-a.y, cx = c.x-a.x, cy = c.y-a.y
        let determinant = 2 * (bx*cy - by*cx)
        guard abs(determinant) > 0.02 * length * length else { return nil }
        let bb = bx*bx + by*by, cc = cx*cx + cy*cy
        let center = InkPoint(x:a.x + (bb*cy - cc*by)/determinant,
                              y:a.y + (cc*bx - bb*cx)/determinant)
        let radius = center.distance(a)
        let error = points.map { abs(center.distance($0)-radius) }.max() ?? 0
        guard radius > 0, error < min(length * 0.039,radius * 0.12) else { return nil }
        let start = atan2(a.y-center.y,a.x-center.x)
        var sweep = atan2(c.y-center.y,c.x-center.x)-start
        if determinant > 0 && sweep < 0 { sweep += 2 * .pi }
        if determinant < 0 && sweep > 0 { sweep -= 2 * .pi }
        guard abs(radius * abs(sweep)-length) < length * 0.16 else { return nil }
        return points.indices.map { i in
            let angle = start + sweep * Double(i) / Double(points.count-1)
            return InkPoint(x:center.x + radius*cos(angle),y:center.y + radius*sin(angle),force:points[i].force)
        }
    }

    private static func polygon(_ corners: [InkPoint], end: InkPoint, direction: Double) -> Self? {
        let center = mean(corners)
        let n = corners.count
        let radius = corners.reduce(0.0) { $0 + $1.distance(center) } / Double(n)
        guard radius > 0, center.distance(end) > radius*0.08 else { return nil }
        var rightAngles = true
        for i in corners.indices {
            let a = corners[(i+n-1)%n], b = corners[i], c = corners[(i+1)%n]
            let dot = (a.x-b.x)*(c.x-b.x) + (a.y-b.y)*(c.y-b.y)
            let length = a.distance(b)*b.distance(c)
            if length < 0.00001 { return nil }
            if abs(dot/length) > 0.33 { rightAngles = false }
        }
        let first = corners[0]
        var path = corners + [first]
        let kind: Kind = n == 3 ? .triangle : (rightAngles ? .rectangle : .quad)
        var regular = [InkPoint]()
        if kind == .rectangle {
            let a = corners[0], b = corners[1], c = corners[2], d = corners[3]
            let heading = atan2(b.y-a.y+d.y-c.y,b.x-a.x+d.x-c.x)
            let w = (a.distance(b)+c.distance(d)) / 4
            let h = (a.distance(d)+b.distance(c)) / 4
            let half = (w+h)/2
            path = []
            for i in 0...4 {
                let x = i == 1 || i == 2 ? 1.0 : -1.0
                let y = (i == 2 || i == 3 ? 1.0 : -1.0) * direction
                func vertex(_ rx: Double,_ ry: Double) -> InkPoint {
                    InkPoint(x:center.x + x*rx*cos(heading) - y*ry*sin(heading),
                             y:center.y + x*rx*sin(heading) + y*ry*cos(heading),force:corners[i%n].force)
                }
                path.append(vertex(w,h))
                regular.append(vertex(half,half))
            }
        } else {
            let start = atan2(first.y-center.y,first.x-center.x)
            for i in 0...n {
                let angle = start + direction * 2 * .pi * Double(i%n) / Double(n)
                regular.append(InkPoint(x:center.x+radius*cos(angle),y:center.y+radius*sin(angle),
                                        force:corners[i%n].force))
            }
        }
        return Self(kind:kind,pivot:center,handle:end,path:path,regular:regular)
    }

    private static func oval(_ points: [InkPoint], center: InkPoint, direction: Double) -> Self? {
        // The principal axis provides the tilt even when the artist starts
        // the stroke midway around a rotated ellipse.
        var xx = 0.0, yy = 0.0, xy = 0.0
        for p in points.dropLast() {
            let x = p.x-center.x, y = p.y-center.y
            xx += x*x; yy += y*y; xy += x*y
        }
        let heading = atan2(2*xy,xx-yy)/2
        let c = cos(heading), s = sin(heading)
        let local = points.map { p in
            let x = p.x-center.x, y = p.y-center.y
            return InkPoint(x:c*x + s*y,y:c*y - s*x,force:p.force)
        }
        let xs = local.map(\.x), ys = local.map(\.y)
        guard let left = xs.min(),let right = xs.max(),let top = ys.min(),let bottom = ys.max() else { return nil }
        let rx = (right-left)/2, ry = (bottom-top)/2
        guard min(rx,ry) > max(rx,ry) * 0.08 else { return nil }
        let x = (right+left)/2, y = (bottom+top)/2
        let pivot = InkPoint(x:center.x+x*c-y*s,y:center.y+x*s+y*c)
        let deviation = local.reduce(0.0) { sum,p in
            sum + abs(hypot((p.x-x)/rx,(p.y-y)/ry)-1)
        }
        guard deviation / Double(local.count) < 0.14 else { return nil }
        let start = atan2((local[0].y-y)/ry,(local[0].x-x)/rx)
        let radius = (rx+ry)/2
        var path = [InkPoint](), regular = [InkPoint]()
        for i in points.indices {
            let angle = start + direction * 2 * .pi * Double(i % (points.count-1)) / Double(points.count-1)
            let vx = cos(angle), vy = sin(angle)
            path.append(InkPoint(x:pivot.x + rx*vx*c - ry*vy*s,y:pivot.y + rx*vx*s + ry*vy*c,force:points[i].force))
            regular.append(InkPoint(x:pivot.x + radius*cos(angle+heading),
                                    y:pivot.y + radius*sin(angle+heading),force:points[i].force))
        }
        return Self(kind:.ellipse,pivot:pivot,handle:points[points.count-1],path:path,regular:regular)
    }
}
