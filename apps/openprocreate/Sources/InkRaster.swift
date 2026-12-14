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
