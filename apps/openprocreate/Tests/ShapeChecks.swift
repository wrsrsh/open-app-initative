import Foundation

enum ShapeChecks {
    static func run() {
        func require(_ input: [InkPoint],_ kind: StrokeAssist.Kind) -> StrokeAssist {
            guard let fit = StrokeAssist.recognize(input,scale:1),fit.kind == kind else {
                let actual = StrokeAssist.recognize(input,scale:1)?.kind.rawValue ?? "none"
                preconditionFailure("Expected \(kind.rawValue), got \(actual) for \(input[0])")
            }
            precondition(fit.path == fit.adjusted(to:fit.handle,constrained:false))
            precondition(fit.path.allSatisfy { $0.x.isFinite && $0.y.isFinite })
            return fit
        }
        let start = InkPoint(x:8,y:12,force:0.3)
        let line = require([start,InkPoint(x:50,y:17),InkPoint(x:92,y:23)],.line)
        let aim = InkPoint(x:184,y:41,force:0.8)
        let dragged = line.adjusted(to:aim,constrained:false)
        precondition(dragged[0] == start && dragged[1].distance(aim) < 0.0001)
        let snapped = line.adjusted(to:aim,constrained:true)[1]
        precondition(abs(atan2(snapped.y-start.y,snapped.x-start.x)-Double.pi/12) < 0.0001)
        precondition(StrokeAssist.recognize([start,start],scale:1) == nil)
        precondition(StrokeAssist.recognize(line.path,scale:0.05) == nil)
        precondition(StrokeAssist.recognize(line.path,scale:.nan) == nil)
        _ = require([start,InkPoint(x:79,y:10),InkPoint(x:79,y:89),InkPoint(x:180,y:100)],.polyline)

        var count = 0
        for degrees in stride(from:0,to:360,by:5) {
            let heading = Double(degrees) * .pi / 180
            for direction in [-1.0,1.0] {
                func point(_ x: Double,_ y: Double,_ force: Double = 0.6) -> InkPoint {
                    InkPoint(x:312+x*cos(heading)-y*sin(heading),y:427+x*sin(heading)+y*cos(heading),force:force)
                }
                var oval = [InkPoint](), arc = [InkPoint]()
                for i in 0...180 {
                    // Deliberate sampling bias. The hand accelerates across one side.
                    let t = pow(Double(i)/180,1.7)
                    let angle = direction * t * 2 * .pi + 0.7
                    let jitter = sin(t * 47)
                    oval.append(point((108+jitter)*cos(angle),(53+jitter)*sin(angle),0.4+0.4*t))
                    let turn = direction*t*3.5+1
                    arc.append(point(95*cos(turn),95*sin(turn)))
                }
                _ = require(arc,.arc)
                let ellipse = require(oval,.ellipse)
                let circle = ellipse.adjusted(to:ellipse.handle,constrained:true)
                let radii = circle.map { $0.distance(ellipse.pivot) }
                precondition(radii.max()! - radii.min()! < 0.0001)
                precondition(ellipse.path.first!.distance(ellipse.path.last!) < 0.0001)
                precondition(ellipse.path.first!.force == 0.4 && ellipse.path.last!.force == 0.8)

                let a = point(-80,-42), b = point(80,-42), c = point(80,42), d = point(-80,42)
                let middle = a.interpolated(b,0.34)
                let sides = [middle,b,c,d,a,middle]
                let rectangle = require(direction > 0 ? sides : Array(sides.reversed()),.rectangle)
                let square = rectangle.adjusted(to:rectangle.handle,constrained:true)
                precondition(abs(square[0].distance(square[1])-square[1].distance(square[2])) < 0.001)
                _ = require([a,b,point(2,109),a],.triangle)
                count += 4
            }
        }
        print("Checked \(count) tilted shapes, nonuniform sampling, angle snapping, pressure and drag correction")
    }
}
