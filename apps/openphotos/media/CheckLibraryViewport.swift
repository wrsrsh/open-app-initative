import Foundation

@main
struct CheckLibraryViewport {
    static func main() {
        let sizes = [(320.0,568.0),(392.0,852.0),(402.0,874.0),(744.0,1133.0),(1024.0,768.0)]
        var cases = 0
        for (w,h) in sizes {
            for source in LibraryViewport.densities {
                let sourceGap = LibraryViewport.gap(source)
                let step = (w+sourceGap) / Double(source)
                let top = 133.0
                for inward in [true,false] {
                    let target = LibraryViewport.adjacent(to:source,inward:inward)
                    if target == source {
                        precondition((inward && source == 1) || (!inward && source == 9))
                        continue
                    }
                    precondition(LibraryViewport.adjacent(to:target,inward:!inward) == source)
                    for count in [1,2,3,4,17,18,35,36,143,613] {
                        let first = LibraryViewport(width:w,height:h,offset:-20,header:top,columns:source,count:count)
                        precondition(first.zoom(to:target)?.start == true)
                        precondition(first.zoom(to:target)?.index == 0)
                        for i in 0..<count {
                            let y = 0.28 + 0.13 * Double(i % 5)
                            let x = (Double(i % source)+0.5)*step/w
                            let offset = top + (Double(i/source)+0.5)*step - y*h
                            let view = LibraryViewport(width:w,height:h,offset:offset,header:top,columns:source,count:count)
                            let result = view.zoom(to:target,pinch:CGPoint(x:x,y:y))!
                            precondition(result.index == i && !result.start)
                            precondition((0...1).contains(result.anchorY))
                            let targetGap = LibraryViewport.gap(target)
                            let side = (w+targetGap)/Double(target)-targetGap
                            if result.anchorY > 0 && result.anchorY < 1 && h-side > 1 {
                                let adjusted = (h-side)*result.anchorY + side*0.5
                                precondition(abs(adjusted-y*h) < 1e-6)
                            }
                            let menu = view.zoom(to:target)!
                            precondition((0..<count).contains(menu.index))
                            precondition(menu.index % source == 0)
                            cases += 1
                        }
                    }
                }
            }
        }
        let empty = LibraryViewport(width:390,height:844,offset:0,header:133,columns:3,count:0)
        precondition(empty.zoom(to:2) == nil && empty.zoom(to:3) == nil)
        print("Verified \(cases) menu and pinch targets across all densities, partial rows and five viewport sizes")
    }
}
