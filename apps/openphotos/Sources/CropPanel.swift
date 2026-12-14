import SwiftUI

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
            HStack(spacing: 0) {
                Button { locked.toggle() } label: {
                    Image(systemName: locked ? "lock.fill" : "lock.open")
                        .frame(width: 80, height: 44)
                        .foregroundStyle(locked ? Color.accentColor : Color.primary)
                }
                .accessibilityLabel(locked ? "Unlock Aspect Ratio" : "Lock Aspect Ratio")
                .accessibilityIdentifier("ratio.lock")
                Spacer(minLength: 0)
                orientationButton(true)
                orientationButton(false)
                Spacer(minLength: 0)
                Button("Reset", action: reset).font(.callout.weight(.semibold))
                    .frame(width: 80, height: 44).accessibilityIdentifier("ratio.reset")
            }
            .padding(.horizontal, 18)
            ScrollViewReader { reader in
                ScrollView(.horizontal) {
                    HStack(spacing: 10) {
                        ForEach(Ratio.allCases) { ratio in
                            Button {
                                choose(ratio)
                                locked = ratio != .freeform
                                withAnimation(.snappy) { reader.scrollTo(ratio, anchor: .center) }
                            } label: {
                                Text(ratio.label).textCase(.uppercase).font(.footnote.weight(.medium))
                                    .foregroundStyle(ratio == edit.ratio ? .primary : .secondary)
                                    .padding(.horizontal, 7).padding(.vertical, 4)
                                    .background(ratio == edit.ratio ? Color.secondary.opacity(0.2) : .clear, in: .capsule)
                                    .frame(minHeight: 44)
                                    .contentShape(Rectangle())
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
        let selected = edit.cropRatio.map { $0 != 1 && ($0 < 1) == portrait } ?? false
        return Button { orient(portrait) } label: {
            Image(systemName: portrait ? "rectangle.portrait" : "rectangle")
                .foregroundStyle(selected ? Color(uiColor: .systemBackground) : .primary)
                .frame(width: 25, height: 25)
                .background(selected ? Color.primary.opacity(0.78) : .clear, in: .rect(cornerRadius: 5))
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .disabled(edit.cropRatio == nil || edit.cropRatio == 1)
        .accessibilityLabel(portrait ? "Portrait" : "Landscape")
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityIdentifier(portrait ? "ratio.vertical" : "ratio.horizontal")
    }
}
