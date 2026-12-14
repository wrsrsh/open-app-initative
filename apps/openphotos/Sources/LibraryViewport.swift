import Foundation

/// Only media eligible for the Library can trigger the screenshot recovery action.
/// Avoid scanning the catalog on every scroll or while a filter has no matches.
enum LibraryPlaceholder: Equatable {
    case noMedia, filtered, screenshotsOff

    init?(gridIsEmpty: Bool, hasFilters: Bool, showScreenshots: Bool,
          hasVisibleScreenshot: @autoclosure () -> Bool) {
        guard gridIsEmpty else { return nil }
        if hasFilters { self = .filtered }
        else if !showScreenshots && hasVisibleScreenshot() { self = .screenshotsOff }
        else { self = .noMedia }
    }
}

/// Grid coordinates are points in the full scrolling viewport. The offset
/// includes the top inset. The first square begins below the library header.
struct LibraryViewport: Equatable {
    let width: Double
    let height: Double
    let offset: Double
    let header: Double
    let columns: Int
    let count: Int

    static let densities = [1, 2, 3, 5, 9]
    static func gap(_ columns: Int) -> Double { columns > 5 ? 1 : 5.0 / 3 }

    static func adjacent(to columns: Int, inward: Bool) -> Int {
        guard let index = densities.firstIndex(of:columns) else { return 3 }
        return densities[min(densities.count - 1,max(0,index + (inward ? -1 : 1)))]
    }

    private func stride(_ density: Int) -> Double {
        (width + Self.gap(density)) / Double(max(1,density))
    }

    /// The date scale appears well before the exact end. Using that wider
    /// threshold to anchor selection would also scroll a short library away
    /// from its first row whenever the bottom toolbar changes height.
    func followsEnd(remaining: Double) -> Bool {
        guard count > 0, offset.isFinite, remaining.isFinite else { return false }
        return offset > 1 && remaining <= 12 && offset > remaining
    }

    var leadingRow: Int {
        guard count > 0,columns > 0,width > 0,offset.isFinite else { return 0 }
        let row = max(0,(offset + 0.46 * stride(columns)) / stride(columns))
        return Int(min(row,Double((count - 1) / columns)))
    }

    struct Destination: Equatable {
        let index: Int
        let anchorY: Double
        let start: Bool
    }

    func zoom(to next: Int, pinch: CGPoint? = nil) -> Destination? {
        guard count > 0, Self.densities.contains(columns), Self.densities.contains(next),
              columns != next, width > 0, height > 0, offset.isFinite,
              header.isFinite, width.isFinite, height.isFinite else { return nil }

        let sourceStep = stride(columns)
        let x = max(0,min(1,pinch?.x ?? 0))
        let y = max(0,min(height,(pinch?.y ?? 0) * height))
        let column = min(columns-1,Int(x * width / sourceStep))
        let row = pinch == nil ? leadingRow :
            Int(min(Double((count-1)/columns),max(0,(offset + y - header) / sourceStep)))
        let index = min(count-1,row * columns + column)
        let targetSide = stride(next) - Self.gap(next)
        // ScrollViewProxy aligns the same UnitPoint in the cell and viewport.
        // Solve for the point that leaves the selected center under the pinch.
        let desiredTop = pinch == nil ? header : y - targetSide/2
        let anchor = max(0,min(1,desiredTop/max(1,height - targetSide)))
        return Destination(index:index,anchorY:anchor,start:pinch == nil && index < next)
    }
}

/// Position cards using the full scrolling viewport. A year's cover stays
/// within the current overview. A month's heading opens below the status bar.
struct PeriodPlacement: Equatable {
    let viewport: CGSize
    let isYear: Bool
    let titleHeight: CGFloat
    let topInset: CGFloat
    let sideInset: CGFloat = 20
    let bottomInset: CGFloat = 62
    let gap: CGFloat = 30
    let captionGap: CGFloat = 9

    var cardHeight: CGFloat {
        let width = max(1, viewport.width - 2 * sideInset)
        return isYear ? width * 0.75 : width / 1.5 + titleHeight + captionGap
    }

    var step: CGFloat { cardHeight + gap }

    func initialAnchor(index: Int?, count: Int) -> CGFloat {
        guard let index, count > 1, (0..<count).contains(index) else { return 1 }
        if isYear {
            return count - index <= 3 ? 1 : CGFloat(index) / CGFloat(count - 1)
        }
        let length = topInset + CGFloat(count) * step - gap + bottomInset
        let travel = max(1, length - viewport.height)
        return min(1, CGFloat(index) * step / travel)
    }

    /// ScrollViewReader aligns the same fractional point in the target
    /// and the viewport. Solve for the header inset, and use a top anchor
    /// for a card taller than the available space.
    var destinationAnchor: CGFloat {
        guard !isYear else { return 0.24 }
        let travel = viewport.height - cardHeight
        return travel > topInset ? topInset / travel : 0
    }
}
