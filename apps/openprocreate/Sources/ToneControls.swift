import SwiftUI

/// Keep the preview above the canvas. Comparing the unmodified layer does
/// not replace the pending values or put a temporary image in history.
struct ToneControls: View {
    @Bindable var session: CanvasSession

    private enum SectionName: String, CaseIterable {
        case color = "Color", light = "Light", blur = "Blur"
    }
    @State private var section: SectionName
    private var neutral: Bool { session.tone == ToneAdjustment() }

    init(session: CanvasSession) {
        self.session = session
        let tone = session.tone
        let initial: SectionName = tone.blur > 0 ? .blur : tone.saturation == 1 && tone.contrast != 1 ? .light : .color
        _section = State(initialValue: initial)
    }

    var body: some View {
        VStack(spacing: 11) {
            HStack {
                Button("Cancel") { session.cancel() }
                    .accessibilityIdentifier("tone-cancel")
                Spacer()
                Text(session.selection == nil ? "Layer" : "Selection")
                    .font(.headline).accessibilityIdentifier("tone-scope")
                Spacer()
                Button("Apply") { session.applyTone() }
                    .fontWeight(.semibold).accessibilityIdentifier("tone-apply")
            }
            HStack(spacing: 6) {
                Picker("Adjust", selection: $section) {
                    ForEach(SectionName.allCases, id: \.self) { group in
                        Text(group.rawValue).tag(group)
                    }
                }.pickerStyle(.segmented)
                Button {
                    session.originalTone.toggle()
                } label: {
                    Image(systemName: session.originalTone ? "eye.slash" : "eye")
                        .frame(width: 38, height: 35)
                        .foregroundStyle(session.originalTone ? Color.white : .blue)
                        .background(session.originalTone ? Color.blue : Color.white.opacity(0.1), in: Capsule())
                }
                .buttonStyle(.plain)
                .disabled(neutral)
                .accessibilityLabel(session.originalTone ? "Show preview" : "Show original")
                .accessibilityIdentifier("tone-compare")
                Button {
                    session.resetTone()
                } label: {
                    Image(systemName: "arrow.counterclockwise")
                        .frame(width: 36, height: 35).contentShape(Rectangle())
                }
                .disabled(neutral).accessibilityLabel("Reset adjustments")
                .accessibilityIdentifier("tone-reset")
            }
            VStack(spacing: 8) {
                switch section {
                case .color:
                    slider("Hue", value: $session.tone.hue, range: -Double.pi...Double.pi,
                           readout: "\(Int((session.tone.hue * 180 / .pi).rounded()))°",
                           colors: [.cyan, .blue, .purple, .pink, .red, .yellow, .green, .cyan])
                    slider("Saturation", value: $session.tone.saturation, range: 0...2,
                           readout: percent(session.tone.saturation),
                           colors: [.gray, .orange, .red])
                case .light:
                    slider("Brightness", value: $session.tone.brightness, range: -0.75...0.75,
                           readout: percent(session.tone.brightness),
                           colors: [.black, .gray, .white])
                    slider("Contrast", value: $session.tone.contrast, range: 0.1...2,
                           readout: percent(session.tone.contrast),
                           colors: [.gray, .black, .white])
                case .blur:
                    slider("Gaussian Blur", value: $session.tone.blur, range: 0...48,
                           readout: "\(Int(session.tone.blur.rounded())) px",
                           colors: [.blue, .cyan, .white])
                }
            }.disabled(session.originalTone)
            if session.originalTone {
                Text("Showing original").font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
            }
        }
        .font(.subheadline)
    }

    private func percent(_ value: Double) -> String { "\(Int((value * 100).rounded()))%" }

    private func slider(_ label: String, value: Binding<Double>, range: ClosedRange<Double>,
                        readout: String, colors: [Color]) -> some View {
        HStack(spacing: 8) {
            Text(label).font(.footnote.weight(.medium))
                .lineLimit(1).minimumScaleFactor(0.74).frame(width: 87, alignment: .leading)
            VStack(spacing: 0) {
                Slider(value: value, in: range)
                    .accessibilityLabel(label)
                    .accessibilityIdentifier("studio-slider-" + label)
                LinearGradient(colors: colors, startPoint: .leading, endPoint: .trailing)
                    .frame(height: 3).clipShape(Capsule()).padding(.horizontal, 3)
                    .accessibilityHidden(true)
            }
            Text(readout).font(.caption.monospacedDigit()).frame(width: 47, alignment: .trailing)
        }
    }
}
