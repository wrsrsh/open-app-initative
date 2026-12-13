import SwiftUI

/// Read thumbnails at equal intervals from the original, including the trimmed-away parts.
/// Moving either handle always addresses the same source second on the next edit.
struct MovieStrip: View {
    let url: URL
    let range: MovieSelection
    let position: Double
    let changeStart: (Double) -> Void
    let changeEnd: (Double) -> Void
    let seek: (Double) -> Void
    @State private var thumbnails = [Int: UIImage]()
    @State private var drag: Drag?
    private let count = 9
    private let grip: CGFloat = 13

    private enum Drag {
        case start(Double), end(Double), playhead
    }

    var body: some View {
        GeometryReader { geometry in
            let width = max(1, geometry.size.width - 2 * grip)
            let scale = width / max(0.001, range.duration)
            let first = grip + range.start * scale
            let last = grip + range.end * scale
            ZStack(alignment: .leading) {
                HStack(spacing: 0) {
                    ForEach(0..<count, id: \.self) { index in
                        Color(white: 0.16)
                            .frame(width: width / CGFloat(count), height: 46)
                            .overlay {
                                if let image = thumbnails[index] {
                                    Image(uiImage: image).resizable().scaledToFill()
                                }
                            }
                            .clipped()
                    }
                }
                .overlay {
                    HStack(spacing: 0) {
                        Color.black.opacity(0.67).frame(width: max(0, first - grip))
                        Spacer(minLength: 0)
                        Color.black.opacity(0.67).frame(width: max(0, grip + width - last))
                    }
                }
                .offset(x: grip)
                RoundedRectangle(cornerRadius: 7)
                    .strokeBorder(.yellow, lineWidth: 3)
                    .frame(width: max(2 * grip, last - first + 2 * grip), height: 52)
                    .offset(x: first - grip)
                handle("chevron.compact.left").offset(x: first - grip)
                handle("chevron.compact.right").offset(x: last)
                Capsule().fill(.white).frame(width: 3, height: 54)
                    .shadow(color: .black, radius: 1)
                    .offset(x: grip + range.constrain(position) * scale - 1.5)
            }
            .frame(width: geometry.size.width, height: 56, alignment: .leading)
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0).onChanged { value in
                if drag == nil {
                    let x = value.startLocation.x
                    let left = abs(x - (first - grip / 2))
                    let right = abs(x - (last + grip / 2))
                    if left < 22 && left <= right { drag = .start(range.start) }
                    else if right < 22 { drag = .end(range.end) }
                    else { drag = .playhead }
                }
                switch drag {
                case .start(let initial): changeStart(initial + value.translation.width / scale)
                case .end(let initial): changeEnd(initial + value.translation.width / scale)
                case .playhead: seek((value.location.x - grip) / scale)
                case nil: break
                }
            }.onEnded { _ in drag = nil })
        }
        .frame(height: 56)
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityHidden(true) // Named native sliders supply precise, adjustable alternatives.
        .task(id: url) {
            thumbnails.removeAll()
            guard range.duration > 0 else { return }
            for index in 0..<count {
                let second = range.duration * (Double(index) + 0.5) / Double(count)
                let frame = try? await PhotoRenderer.still(url, second: second, size: 192)
                guard !Task.isCancelled else { return }
                thumbnails[index] = frame
            }
        }
    }

    private func handle(_ icon: String) -> some View {
        Image(systemName: icon).font(.system(size: 19, weight: .bold))
            .foregroundStyle(.black).frame(width: grip, height: 52)
            .background(.yellow, in: .rect(cornerRadius: 5))
    }
}
