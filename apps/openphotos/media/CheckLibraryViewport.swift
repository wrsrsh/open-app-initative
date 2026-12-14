import Foundation

@main
struct CheckLibraryViewport {
    static func main() {
        // The eligibility flag excludes Hidden and Recently Deleted, including
        // when a saved preference hides screenshots in an otherwise empty catalog.
        func placeholder(empty: Bool = true, filtered: Bool = false, show: Bool = false,
                         eligible: Bool = true) -> LibraryPlaceholder? {
            var inspected = false
            func hasVisibleScreenshot() -> Bool { inspected = true; return eligible }
            let result = LibraryPlaceholder(gridIsEmpty: empty, hasFilters: filtered, showScreenshots: show,
                                            hasVisibleScreenshot: hasVisibleScreenshot())
            precondition(inspected == (empty && !filtered && !show))
            return result
        }
        precondition(placeholder(empty: false) == nil)
        precondition(placeholder() == .screenshotsOff)
        precondition(placeholder(eligible: false) == .noMedia)
        precondition(placeholder(show: true, eligible: false) == .noMedia)
        precondition(placeholder(filtered: true) == .filtered)
        precondition(placeholder(filtered: true, eligible: false) == .filtered)
        precondition(placeholder(empty: false, filtered: true) == nil)
        precondition(placeholder(empty: false, show: true) == nil)
        print("Verified screenshot recovery, empty and filtered grids, and lazy visibility checks")
        let sizes = [(320.0,568.0),(392.0,852.0),(402.0,874.0),(744.0,1133.0),(1024.0,768.0)]
        for count in [1, 15, 18, 609] {
            func followsEnd(_ offset: Double, _ remaining: Double) -> Bool {
                LibraryViewport(width: 393, height: 852, offset: offset, header: 133, columns: 3,
                                count: count).followsEnd(remaining: remaining)
            }
            precondition(!followsEnd(0,0) && !followsEnd(0,48))
            precondition(!followsEnd(0.7,-10) && !followsEnd(-10,0))
            precondition(!followsEnd(2,6) && !followsEnd(760,35))
            precondition(followsEnd(95,0) && followsEnd(41,-8))
            precondition(followsEnd(15,4) && !followsEnd(.nan,0))
        }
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
        var monthCases = 0
        for (w,h) in sizes {
            for caption: CGFloat in [22, 26, 33, 49, 65] {
                for inset: CGFloat in [62, 70, 88] {
                    let monthly = PeriodPlacement(viewport: CGSize(width:w,height:h), isYear:false,
                                                  titleHeight:caption, topInset:inset)
                    let yearly = PeriodPlacement(viewport: CGSize(width:w,height:h), isYear:true,
                                                 titleHeight:caption, topInset:inset)
                    precondition(monthly.initialAnchor(index: nil, count: 0) == 1)
                    precondition(yearly.initialAnchor(index: 5, count: 8) == 1)
                    precondition(yearly.initialAnchor(index: 0, count: 8) == 0)
                    for total in [2, 4, 9, 36, 105] {
                        let movement = max(0, inset + CGFloat(total) * monthly.step - monthly.gap + monthly.bottomInset - h)
                        for i in 0..<total {
                            let first = monthly.initialAnchor(index:i, count:total)
                            let resolved = monthly.destinationAnchor
                            precondition((0...1).contains(first) && (0...1).contains(resolved))
                            let target = min(movement, CGFloat(i) * monthly.step)
                            precondition(abs(first*movement-target) < 1e-6)
                            if monthly.cardHeight + inset < h {
                                precondition(abs(resolved * (h-monthly.cardHeight)-inset) < 1e-6)
                            } else { precondition(resolved == 0) }
                            monthCases += 1
                        }
                    }
                }
            }
        }
        print("Verified \(monthCases) month positions, including oversized cards and end-of-year limits")
        let empty = LibraryViewport(width:390,height:844,offset:0,header:133,columns:3,count:0)
        precondition(empty.zoom(to:2) == nil && empty.zoom(to:3) == nil)
        print("Verified \(cases) menu and pinch targets across all densities, partial rows and five viewport sizes")
    }
}
