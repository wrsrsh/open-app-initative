import SwiftUI
import UIKit

private struct PickerReticle: View {
    let color: Color
    var primary = true

    var body: some View {
        let diameter: CGFloat = primary ? 22 : 17
        Circle().fill(color)
            .frame(width: diameter, height: diameter)
            .overlay(Circle().stroke(.black.opacity(0.42), lineWidth: primary ? 4.5 : 3))
            .overlay(Circle().stroke(.white, lineWidth: primary ? 2.6 : 1.7))
            .shadow(color: .black.opacity(0.32), radius: 2, y: 1)
            .allowsHitTesting(false)
    }
}

private let pickerHues: [Color] = (0...96).map {
    Color(hue: Double($0) / 96, saturation: 1, brightness: 1)
}

/// Hue and tone use separate touch regions. A drag which begins in one
/// region can cross the other without changing what the artist is adjusting.
struct StudioDisc: View {
    @Binding var hue: Double
    @Binding var saturation: Double
    @Binding var brightness: Double
    @State private var expanded = false
    @GestureState private var resizing = false
    @State private var initial: (hue: Double, tone: DiscTone)?
    @GestureState private var dragged = false

    private static let mask: UIImage? = {
        let side = 464
        var bytes = DiscTone.overlay(side: side)
        return bytes.withUnsafeMutableBytes { buffer -> UIImage? in
            let info = CGBitmapInfo.byteOrder32Big.rawValue | CGImageAlphaInfo.premultipliedLast.rawValue
            guard let surface = CGContext(data: buffer.baseAddress, width: side, height: side,
                                          bitsPerComponent: 8, bytesPerRow: side * 4,
                                          space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: info),
                  let image = surface.makeImage() else { return nil }
            return UIImage(cgImage: image)
        }
    }()

    private var radius: CGFloat { expanded ? 113 : 83 }
    private let ring: CGFloat = 103
    private var color: Pigment { Pigment(hue: hue, saturation: saturation, value: brightness) }

    private var surface: some View {
        let center = DiscTone(saturation, brightness).location
        let angle = hue * .pi * 2
        let tint = Color(hue: hue, saturation: 1, brightness: 1)
        return ZStack {
            if !expanded {
                Circle().stroke(AngularGradient(colors: pickerHues, center: .center), lineWidth: 30)
                    .frame(width: ring * 2, height: ring * 2)
                PickerReticle(color: tint)
                    .offset(x: ring * cos(angle), y: ring * sin(angle))
            }
            Circle().fill(tint)
                .overlay {
                    if let mask = Self.mask {
                        Image(uiImage: mask).resizable().interpolation(.high)
                    } else {
                        LinearGradient(colors: [.white, .clear], startPoint: .leading, endPoint: .trailing)
                        LinearGradient(colors: [.clear, .black], startPoint: .top, endPoint: .bottom)
                    }
                }
                .frame(width: radius * 2, height: radius * 2).clipShape(Circle())
            PickerReticle(color: color.color)
                .offset(x: center.x * radius, y: center.y * radius)
        }
        .frame(width: 240, height: 240)
        .contentShape(Circle())
        .highPriorityGesture(DragGesture(minimumDistance: 0)
            .updating($dragged) { _, state, _ in state = true }
            .onChanged { value in
                guard !resizing else { return }
                if initial == nil { initial = (hue, DiscTone(saturation, brightness)) }
                if !expanded && distance(value.startLocation) > 86 {
                    hue = HarmonyScheme.values(at: unitPoint(value.location), keeping: hue).hue
                } else { pick(value.location) }
            })
        .simultaneousGesture(SpatialTapGesture(count: 2).onEnded { gesture in
            guard expanded || distance(gesture.location) <= 86 else { return }
            pick(gesture.location, snap: true)
        })
        .simultaneousGesture(MagnifyGesture().updating($resizing) { _, state, _ in
            state = true
        }.onChanged { _ in
            if let initial {
                hue = initial.hue
                saturation = initial.tone.saturation
                brightness = initial.tone.brightness
            }
        }.onEnded { value in
            if value.magnification > 1.08 { expanded = true }
            if value.magnification < 0.92 { expanded = false }
        })
        .onChange(of: dragged) { _, active in if !active { initial = nil } }
        .accessibilityElement(children: .ignore)
        .accessibilityIdentifier("disc-picker")
        .accessibilityLabel(expanded ? "Saturation disc" : "Color disc")
        .accessibilityValue("#" + color.hex)
        .accessibilityHint("Drag inside the disc. Double-tap for a pure value. Pinch to resize.")
    }

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            surface
            Button { expanded.toggle() } label: {
                Image(systemName: expanded ? "minus.magnifyingglass" : "plus.magnifyingglass")
                    .font(.callout.weight(.medium))
                    .frame(width: 34, height: 34).contentShape(Rectangle())
            }
            .buttonStyle(.plain).foregroundStyle(.secondary)
            .accessibilityIdentifier("disc-zoom").accessibilityLabel(expanded ? "Show hue ring" : "Expand disc")
        }
    }

    private func distance(_ p: CGPoint) -> CGFloat { hypot(p.x - 120, p.y - 120) }

    private func unitPoint(_ p: CGPoint) -> CGPoint {
        CGPoint(x: (p.x - 120) / radius, y: (p.y - 120) / radius)
    }

    private func pick(_ p: CGPoint, snap: Bool = false) {
        let contact = DiscTone(at: unitPoint(p))
        let tone = snap ? contact.snapped : contact
        saturation = tone.saturation
        brightness = tone.brightness
    }
}

/// The outer edge is fully saturated. Moving toward the center preserves
/// hue while reducing saturation. All suggested shades share one value.
struct HarmonyWheel: View {
    @Binding var hue: Double
    @Binding var saturation: Double
    @Binding var brightness: Double
    @Binding var scheme: HarmonyScheme
    let palette: [Pigment]
    let save: ([Pigment]) -> Void

    private let radius: CGFloat = 85
    private var hues: [Double] { scheme.hues(hue) }
    private var colors: [Pigment] {
        hues.map { Pigment(hue: $0, saturation: saturation, value: brightness) }
    }
    private var saved: Bool {
        let present = Set(palette.map(\.hex))
        return colors.allSatisfy { present.contains($0.hex) }
    }

    var body: some View {
        VStack(spacing: 7) {
            HStack {
                Menu {
                    ForEach(HarmonyScheme.allCases, id: \.self) { value in
                        Button { scheme = value } label: {
                            if scheme == value { Label(value.rawValue, systemImage: "checkmark") }
                            else { Text(value.rawValue) }
                        }
                    }
                } label: {
                    HStack(spacing: 5) {
                        Text(scheme.rawValue).font(.subheadline.weight(.semibold))
                            .lineLimit(1).minimumScaleFactor(0.76)
                        Image(systemName: "chevron.down").font(.caption.bold())
                    }.frame(minHeight: 31)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("harmony-mode").accessibilityLabel(scheme.rawValue)
                Spacer(minLength: 6)
                Button { save(colors) } label: {
                    Image(systemName: saved ? "checkmark.circle.fill" : "plus.circle")
                        .font(.title3).frame(width: 36, height: 32).contentShape(Rectangle())
                }
                .disabled(saved)
                .accessibilityLabel(saved ? "Colors saved" : "Save colors")
                .accessibilityIdentifier("harmony-save")
            }
            wheel
            HStack(spacing: 8) {
                Image(systemName: "sun.min").foregroundStyle(.secondary)
                Slider(value: $brightness, in: 0...1)
                    .accessibilityLabel("Harmony brightness").accessibilityIdentifier("harmony-value")
                Image(systemName: "sun.max").foregroundStyle(.secondary)
            }
            HStack(spacing: 4) {
                ForEach(Array(colors.enumerated()), id: \.offset) { index, pigment in
                    Button { hue = hues[index] } label: {
                        RoundedRectangle(cornerRadius: 6).fill(pigment.color)
                            .frame(maxWidth: .infinity, minHeight: 33, maxHeight: 33)
                            .overlay(RoundedRectangle(cornerRadius: 6)
                                .stroke(.white.opacity(index == 0 ? 0.74 : 0.18), lineWidth: index == 0 ? 2 : 1))
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain).accessibilityLabel("#" + pigment.hex)
                    .accessibilityAddTraits(index == 0 ? .isSelected : [])
                    .accessibilityIdentifier("harmony-choice-" + String(index))
                }
            }
        }
    }

    private var wheel: some View {
        let coordinates = hues.map { HarmonyScheme.point(hue: $0, saturation: saturation) }
        let size = 2 * radius
        return ZStack {
            Circle().fill(AngularGradient(colors: pickerHues, center: .center))
            Circle().fill(RadialGradient(colors: [.white, .white.opacity(0)], center: .center,
                                         startRadius: 0, endRadius: radius))
            Circle().fill(.black.opacity(1 - brightness))
            Path { shape in
                for (i, p) in coordinates.enumerated() {
                    let spot = CGPoint(x: (p.x + 1) * radius, y: (p.y + 1) * radius)
                    if i == 0 { shape.move(to: spot) } else { shape.addLine(to: spot) }
                }
                shape.closeSubpath()
            }.stroke(.white.opacity(0.65), lineWidth: 1.25)
            ForEach(Array(coordinates.indices.reversed()), id: \.self) { i in
                let location = coordinates[i]
                PickerReticle(color: colors[i].color, primary: i == 0)
                    .offset(x: location.x * radius, y: location.y * radius)
            }
        }
        .frame(width: size, height: size)
        .contentShape(Circle())
        .highPriorityGesture(DragGesture(minimumDistance: 0).onChanged { drag in
            let point = CGPoint(x: drag.location.x / radius - 1, y: drag.location.y / radius - 1)
            let picked = HarmonyScheme.values(at: point, keeping: hue)
            hue = picked.hue
            saturation = picked.saturation
        })
        .padding(11)
        .accessibilityElement(children: .ignore)
        .accessibilityIdentifier("harmony-picker")
        .accessibilityLabel("Color harmonies")
        .accessibilityValue(colors.map { "#" + $0.hex }.joined(separator: ", "))
    }
}
