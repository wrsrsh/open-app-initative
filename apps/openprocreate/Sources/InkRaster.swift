import Foundation

/// 8-bit RGBA pixels. Flood filling uses horizontal spans to bound the working
/// set independently of the size of a large empty canvas.
struct InkRaster {
    let width: Int
    let height: Int
    var bytes: [UInt8]

    init(width: Int, height: Int) {
        self.width = width
        self.height = height
        self.bytes = Array(repeating: 0, count: width * height * 4)
    }

    private func matches(_ offset: Int, _ target: [UInt8], tolerance: Int) -> Bool {
        for i in 0..<4 where abs(Int(bytes[offset+i]) - Int(target[i])) > tolerance {
            return false
        }
        return true
    }

    @discardableResult
    mutating func drop(_ color: Pigment, atX x: Int, y: Int, tolerance: Int = 12) -> Int {
        guard x >= 0, y >= 0, x < width, y < height else { return 0 }
        let base = (y*width+x)*4
        let target = Array(bytes[base..<(base+4)])
        var fill = [color.red,color.green,color.blue].map { UInt8(clamping: Int(($0 * 255).rounded())) }
        fill.append(255)
        guard fill != target else { return 0 }
        // A similar replacement can still match the source. Reserve one bit per
        // pixel only in that case so the chosen threshold remains meaningful.
        let diff = zip(target,fill).map { abs(Int($0.0)-Int($0.1)) }.max() ?? 1
        let limit = max(0,min(255,tolerance))
        var visited = [UInt8](repeating:0,count:diff <= limit ? (width*height+7)/8 : 0)
        func available(_ offset:Int) -> Bool {
            if !visited.isEmpty {
                let n = offset/4
                if visited[n >> 3] & (1 << (n & 7)) != 0 { return false }
            }
            return matches(offset,target,tolerance:limit)
        }
        var stack = [(x,y)]
        var painted = 0
        let rowSize = width*4
        while let (sx,sy) = stack.popLast() {
            var left = sx
            let row = sy*rowSize
            while left > 0 && available(row+(left-1)*4) { left -= 1 }
            var upSpan = false, downSpan = false
            var offset = row + left*4
            while left < width && available(offset) {
                if !visited.isEmpty {
                    let n = offset/4
                    visited[n >> 3] |= 1 << (n & 7)
                }
                for channel in 0..<4 { bytes[offset+channel] = fill[channel] }
                painted += 1
                if sy > 0 {
                    let up = available(offset-rowSize)
                    if up && !upSpan { stack.append((left,sy-1)) }
                    upSpan = up
                }
                if sy+1 < height {
                    let down = available(offset+rowSize)
                    if down && !downSpan { stack.append((left,sy+1)) }
                    downSpan = down
                }
                left += 1
                offset += 4
            }
        }
        return painted
    }
}

/// The threshold at which a pixel first joins a connected fill is the
/// smallest maximum channel difference on any path back to the seed pixel.
/// Compute it once for a small preview, then dragging the threshold only
/// needs to recolor the mask. Final artwork always uses its full resolution.
struct FloodPreview {
    private let source: InkRaster
    private let thresholds: [UInt8]
    private let color: [UInt8]
    private let identical: Bool

    init?(source: InkRaster, x: Int, y: Int, color: Pigment) {
        let width = source.width, height = source.height
        guard (0..<width).contains(x), (0..<height).contains(y) else { return nil }
        self.source = source
        let seed = y*width+x
        let offset = seed*4
        let original = Array(source.bytes[offset..<(offset+4)])
        self.color = [color.red,color.green,color.blue].map { UInt8(clamping:Int(($0*255).rounded())) } + [255]
        identical = self.color == original
        guard !identical else { thresholds = []; return }
        var levels = [UInt8](repeating:255,count:width*height)
        var pending = [[Int]](repeating:[],count:255)
        levels[seed] = 0
        pending[0].append(seed)
        func visit(_ index: Int, level: Int) {
            guard levels[index] == 255 else { return }
            var needed = level
            let offset = index*4
            for channel in 0..<4 {
                let difference = abs(Int(source.bytes[offset+channel])-Int(original[channel]))
                needed = max(needed,difference)
            }
            // 255 includes the entire page. Its bucket never needs traversal.
            guard needed < 255 else { return }
            levels[index] = UInt8(needed)
            pending[needed].append(index)
        }
        for level in 0..<255 {
            // Visiting in ascending order guarantees that no later path can
            // improve on the level at which a pixel entered the queue.
            while let index = pending[level].popLast() {
                let column = index % width
                if column > 0 { visit(index-1,level:level) }
                if column+1 < width { visit(index+1,level:level) }
                if index >= width { visit(index-width,level:level) }
                if index+width < levels.count { visit(index+width,level:level) }
            }
        }
        thresholds = levels
    }

    func rendered(tolerance: Int) -> InkRaster {
        guard !identical else { return source }
        let limit = UInt8(clamping:tolerance)
        var output = source
        for i in thresholds.indices where thresholds[i] <= limit {
            let offset = i*4
            output.bytes[offset] = color[0]
            output.bytes[offset+1] = color[1]
            output.bytes[offset+2] = color[2]
            output.bytes[offset+3] = 255
        }
        return output
    }
}

struct ThresholdDrag {
    let origin: CGPoint
    let initial: Int
    let width: CGFloat

    func tolerance(at position: CGPoint) -> Int {
        guard width > 0, position.x.isFinite else { return initial }
        let progress = max(-1,min(1,(position.x-origin.x) / (width*0.76)))
        return max(0,min(255,initial+Int((progress*255).rounded())))
    }
}
