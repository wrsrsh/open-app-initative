import Foundation

enum ViewportChecks {
    static func run() {
        typealias Pair = CanvasViewport.Pair
        let fit = CanvasViewport()
        let views = [CGRect(x: 5,y: 26,width: 393,height: 791),
                     CGRect(x: 0,y: 0,width: 1024,height: 727)]
        let pages = [CGSize(width: 4096,height: 3104),CGSize(width: 800,height: 1680),
                     CGSize(width: 900,height: 900)]
        func expect(_ lhs: CGPoint,_ rhs: CGPoint) {
            precondition(hypot(lhs.x-rhs.x,lhs.y-rhs.y) < 0.00001, "\(lhs) != \(rhs)")
        }
        var checked = 0
        for view in views {
            let x = view.midX, y = view.midY
            let first = Pair(a: CGPoint(x:x-62,y:y-16), b: CGPoint(x:x+62,y:y+16))
            for page in pages {
                for degrees in stride(from: -180, through: 180, by: 2) {
                    let angle = CGFloat(degrees) * .pi / 180 + first.angle
                    for magnification: CGFloat in [0.25, 0.7, 1, 1.8, 3, 9, 12] {
                        let dx = cos(angle) * first.span * magnification / 2
                        let dy = sin(angle) * first.span * magnification / 2
                        let next = Pair(a:CGPoint(x:x+23-dx,y:y-18-dy), b:CGPoint(x:x+23+dx,y:y-18+dy))
                        let result = fit.moving(first,to:next,page:page,in:view)
                        let back = result.moving(next,to:first,page:page,in:view)
                        precondition(abs(result.zoom-magnification) < 0.00001)
                        for (a,b) in [(first.a,next.a),(first.b,next.b),(first.center,next.center)] {
                            let point = fit.documentPoint(at:a,page:page,in:view)
                            expect(result.location(of:point,page:page,in:view),b)
                            expect(result.documentPoint(at:b,page:page,in:view),point)
                            expect(back.location(of:point,page:page,in:view),a)
                        }
                        checked += 1
                    }
                }
                let tiny = Pair(a:CGPoint(x:x-5,y:y),b:CGPoint(x:x+5,y:y))
                let small = fit.moving(first,to:tiny,page:page,in:view)
                precondition(small.zoom == 0.16)
                let quick = small.moving(first,to:tiny,page:page,in:view,ending:true,duration:0.18)
                precondition(quick == fit)
                precondition(fit.moving(tiny,to:first,page:page,in:view).zoom > 12)
                let far = Pair(a: CGPoint(x: x+10_200,y: y+3000),b: CGPoint(x: x+10_012,y: y+3210))
                let distant = fit.moving(first,to:far,page:page,in:view)
                // The nearest point to the screen center need not be the
                // visible part of a slanted edge. Sample the actual perimeter.
                var reachable = false
                for sample in 0...256 {
                    let t = CGFloat(sample) / 256
                    let edges = [CGPoint(x:t * page.width,y:0), CGPoint(x:t * page.width,y:page.height),
                                 CGPoint(x:0,y:t * page.height), CGPoint(x:page.width,y:t * page.height)]
                    if edges.contains(where: { view.contains(distant.location(of:$0,page:page,in:view)) }) {
                        reachable = true
                        break
                    }
                }
                precondition(reachable)
                var onceMore = distant
                onceMore.keepVisible(page:page,in:view)
                expect(onceMore.shift,distant.shift)
                let invalid = Pair(a:.zero,b:.zero)
                precondition(distant.moving(invalid,to:first,page:page,in:view) == distant)
                let nearLevel = Pair(a:first.a,b:CGPoint(x:first.b.x,y:first.b.y+2))
                precondition(fit.moving(first,to:nearLevel,page:page,in:view,ending:true).angle == 0)
            }
        }
        print("Validated \(checked) two-contact positions, inverse joins, zoom limits, reachability and fit")
    }
}
