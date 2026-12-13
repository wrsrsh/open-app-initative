import SwiftUI

/// A region in top-left, unit coordinates, independent of preview resolution.
struct CropBox: Codable, Hashable, Sendable {
    var x = 0.0
    var y = 0.0
    var width = 1.0
    var height = 1.0

    func imageRect(_ area: CGRect) -> CGRect {
        // Core Image uses a bottom-left origin.
        CGRect(x: area.minX + area.width * x, y: area.minY + area.height * (1 - y - height),
               width: area.width * width, height: area.height * height)
    }

    func previewRect(_ size: CGSize) -> CGRect {
        CGRect(x: size.width * x, y: size.height * y, width: size.width * width, height: size.height * height)
    }

    func inside(_ outer: Self) -> Self {
        Self(x: outer.x + x * outer.width, y: outer.y + y * outer.height,
             width: outer.width * width, height: outer.height * height)
    }

    func moved(_ delta: CGSize) -> Self {
        Self(x: min(1 - width, max(0, x - delta.width * width)),
             y: min(1 - height, max(0, y - delta.height * height)),
             width: width, height: height)
    }

    func rotatedLeft() -> Self { Self(x: y, y: 1 - x - width, width: height, height: width) }

    func flipped(vertical: Bool) -> Self {
        Self(x: vertical ? x : 1 - x - width, y: vertical ? 1 - y - height : y, width: width, height: height)
    }

    static func resized(from start: CGPoint, by delta: CGSize, in size: CGSize, locked: Bool) -> Self? {
        guard size.width > 0, size.height > 0 else { return nil }
        let margin = min(26, min(size.width, size.height) * 0.22)
        let leading = start.x <= margin, trailing = start.x >= size.width - margin
        let top = start.y <= margin, bottom = start.y >= size.height - margin
        guard leading || trailing || top || bottom else { return nil }
        let dx = (leading ? delta.width : -delta.width) / size.width
        let dy = (top ? delta.height : -delta.height) / size.height
        var cropX = leading || trailing ? min(0.86, max(0, dx)) : 0
        var cropY = top || bottom ? min(0.86, max(0, dy)) : 0
        if locked {
            cropX = max(cropX, cropY)
            cropY = cropX
        }
        return Self(x: leading ? cropX : trailing ? 0 : cropX / 2,
                    y: top ? cropY : bottom ? 0 : cropY / 2,
                    width: 1 - cropX, height: 1 - cropY)
    }
}

extension Ratio {
    var label: String { self == .wallpaper ? "Wallpaper" : rawValue }
}

extension Adjustment {
    var cropRatio: Double? {
        guard let number = ratio.value else { return nil }
        return reverseRatio == true ? 1 / number : number
    }

    mutating func chooseRatio(_ value: Ratio) {
        ratio = value
        reverseRatio = nil
        cropBox = nil
        zoom = 1
        x = 0
        y = 0
    }

    mutating func setPortrait(_ portrait: Bool) {
        guard let value = ratio.value, value != 1 else { return }
        reverseRatio = portrait == (value < 1) ? nil : true
        cropBox = nil
    }

    mutating func rotateCrop() {
        turns = (turns + 1) % 4
        cropBox = cropBox?.rotatedLeft()
        if let value = ratio.value, value != 1 { reverseRatio = reverseRatio == true ? nil : true }
        (x, y) = (y, -x)
    }

    mutating func mirrorCrop() {
        flipped.toggle()
        let vertical = turns % 2 == 1
        if vertical { y = -y } else { x = -x }
        cropBox = cropBox?.flipped(vertical: vertical)
    }
}

struct CropPanel: View {
    let edit: Adjustment
    @Binding var locked: Bool
    let choose: (Ratio) -> Void
    let orient: (Bool) -> Void
    let reset: () -> Void

    var body: some View {
        VStack(spacing: 2) {
            HStack(spacing: 8) {
                orientationButton(true)
                orientationButton(false)
                Spacer()
                Button { locked.toggle() } label: {
                    Image(systemName: locked ? "lock.fill" : "lock.open").frame(width: 44, height: 44)
                        .foregroundStyle(locked ? .yellow : .primary)
                }
                .accessibilityLabel(locked ? "Unlock Aspect Ratio" : "Lock Aspect Ratio")
                .accessibilityIdentifier("ratio.lock")
                Spacer()
                Button("Reset", action: reset).font(.callout.weight(.semibold))
                    .frame(width: 96, height: 44).accessibilityIdentifier("ratio.reset")
            }
            .padding(.horizontal, 18)
            ScrollViewReader { reader in
                ScrollView(.horizontal) {
                    HStack(spacing: 21) {
                        ForEach(Ratio.allCases) { ratio in
                            Button {
                                choose(ratio)
                                locked = ratio != .freeform
                                withAnimation(.snappy) { reader.scrollTo(ratio, anchor: .center) }
                            } label: {
                                Text(ratio.label).textCase(.uppercase).font(.subheadline.bold())
                                    .foregroundStyle(ratio == edit.ratio ? .primary : .secondary)
                                    .frame(minHeight: 44)
                            }
                            .id(ratio).accessibilityIdentifier("ratio.\(ratio.label)")
                            .accessibilityAddTraits(ratio == edit.ratio ? .isSelected : [])
                        }
                    }.padding(.horizontal, 20)
                }
                .scrollIndicators(.hidden)
                .onAppear { reader.scrollTo(edit.ratio, anchor: .center) }
                .onChange(of: edit.ratio) { _, next in reader.scrollTo(next, anchor: .center) }
            }
        }.buttonStyle(.plain).frame(height: 114)
    }

    private func orientationButton(_ portrait: Bool) -> some View {
        Button { orient(portrait) } label: {
            let selected = edit.cropRatio.map { $0 != 1 && ($0 < 1) == portrait } ?? false
            Image(systemName: portrait ? "rectangle.portrait" : "rectangle")
                .foregroundStyle(selected ? .yellow : .primary)
                .frame(width: 44, height: 44)
        }
        .disabled(edit.cropRatio == nil || edit.cropRatio == 1)
        .accessibilityLabel(portrait ? "Portrait" : "Landscape")
    }
}
