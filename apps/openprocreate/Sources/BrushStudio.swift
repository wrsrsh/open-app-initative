import SwiftUI

/// An independent in-memory canvas. The same DrawingSurface and renderer
/// handle its input. Only explicit edits to the brush settings can be saved.
struct BrushStudio: View {
    let source: CanvasSession
    let onApply: () -> Void
    @State private var pad: CanvasSession
    @State private var dropTarget = ColorDropTarget()
    @State private var response = true
    @State private var naming = false
    @State private var lastSaved: String?
    @Environment(\.dismiss) private var dismiss

    init(source: CanvasSession, onApply: @escaping () -> Void) {
        self.source = source
        self.onApply = onApply
        let tablet = UIDevice.current.userInterfaceIdiom == .pad
        var paper = Artwork("Drawing Pad", width: 1080, height: tablet ? 1170 : 600)
        paper.paper = Pigment(0x151518)
        _pad = State(initialValue: CanvasSession(paper, swatches: source.tools.practiceSettings(),
                                                onSave: { _, _ in }))
    }

    var body: some View {
        NavigationStack {
            GeometryReader { geo in
                if geo.size.width >= 890 && geo.size.height >= 590 {
                    HStack(spacing: 0) {
                        inspectorRail.frame(width: min(220, geo.size.width * 0.19))
                        Divider()
                        settings(sidebar: true).frame(width: min(374, geo.size.width * 0.32))
                        Divider()
                        practice.frame(maxWidth: .infinity, maxHeight: .infinity)
                            .background(Color(white: 0.12))
                    }
                } else if geo.size.width > 690 || geo.size.width > geo.size.height {
                    HStack(spacing: 0) {
                        settings().frame(width: min(350, geo.size.width * 0.43))
                        Divider()
                        practice
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .background(Color(white: 0.15))
                    }
                } else {
                    VStack(spacing: 0) {
                        practice.frame(height: min(310, max(155, geo.size.height * 0.365)))
                            .background(Color(white: 0.15))
                        Divider()
                        settings()
                    }
                }
            }
            .background(Color(white: 0.098))
            .navigationTitle("Brush Studio")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }.accessibilityIdentifier("brush-cancel")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        source.tools.applyPractice(pad.tools)
                        source.save()
                        onApply()
                        dismiss()
                    }
                    .fontWeight(.semibold).accessibilityIdentifier("brush-save")
                }
            }
        }
        .preferredColorScheme(.dark)
        .sheet(isPresented: $naming) {
            BrushNameEditor(library: source.tools) { title in
                if source.tools.keepBrush(named: title, settings: pad.tools) != nil {
                    source.save()
                    lastSaved = title
                }
            }
        }
    }

    private var inspectorRail: some View {
        VStack(alignment: .leading, spacing: 8) {
            Image(uiImage: impression)
                .resizable().scaledToFit().padding(8)
                .background(Color(white: 0.07), in: RoundedRectangle(cornerRadius: 15))
                .accessibilityLabel("Current brush imprint")
            Text(pad.tools.nib.rawValue).font(.headline).padding(.horizontal, 5)
                .accessibilityIdentifier("brush-name")
            Text(pad.tools.nib.family).font(.footnote).foregroundStyle(.secondary).padding(.horizontal, 5)
            Divider().padding(.vertical, 8)
            modeButton("Response", icon: "applepencil", chosen: true)
            modeButton("Stroke", icon: "scribble", chosen: false)
            Spacer(minLength: 18)
            savePreset
        }
        .padding(.horizontal, 12).padding(.vertical, 20)
        .frame(maxHeight: .infinity)
        .background(Color(white: 0.08))
    }

    private func modeButton(_ title: String, icon: String, chosen: Bool) -> some View {
        Button { response = chosen } label: {
            Label(title, systemImage: icon)
                .font(.subheadline.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.78)
                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                .padding(.horizontal, 10)
                .background(response == chosen ? Color.blue : .clear, in: RoundedRectangle(cornerRadius: 9))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain).accessibilityAddTraits(response == chosen ? .isSelected : [])
        .accessibilityIdentifier("brush-mode-" + title)
    }

    private var impression: UIImage {
        let settings = pad.tools
        let length = 180.0
        return PaintRenderer.image(CGSize(width: length, height: length), scale: 2) { context in
            let force = settings.dynamics.weight(0.94)
            let size = 36 + 103 * sqrt(settings.width)
            let point = InkPoint(x: length / 2, y: length / 2, force: force)
            let mark = InkStroke(nib: settings.nib, color: Pigment(0xFFFFFF), diameter: size,
                                 flow: settings.flow, erase: false, points: [point], seed: 132)
            PaintRenderer.draw(mark, in: context)
        }
    }

    private var savePreset: some View {
        VStack(alignment: .leading, spacing: 8) {
            Button { naming = true } label: {
                Label("Save as brush", systemImage: "plus.circle")
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1).minimumScaleFactor(0.76)
                    .frame(maxWidth: .infinity, minHeight: 32)
            }
            .buttonStyle(.bordered)
            .accessibilityIdentifier("brush-save-copy")
            if let lastSaved {
                Label(lastSaved, systemImage: "checkmark.circle.fill")
                    .font(.footnote).foregroundStyle(.secondary)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(lastSaved).accessibilityIdentifier("brush-saved-name")
            }
        }
    }

    private var practice: some View {
        VStack(spacing: 3) {
            HStack(spacing: 12) {
                Text("Drawing Pad").font(.subheadline.bold())
                Spacer()
                Button { pad.undo() } label: {
                    Image(systemName: "arrow.uturn.backward").frame(width: 36, height: 38)
                }
                .disabled(!pad.history.canUndo)
                .accessibilityLabel("Undo practice stroke").accessibilityIdentifier("pad-undo")
                Button { pad.redo() } label: {
                    Image(systemName: "arrow.uturn.forward").frame(width: 36, height: 38)
                }
                .disabled(!pad.history.canRedo)
                .accessibilityLabel("Redo practice stroke").accessibilityIdentifier("pad-redo")
                Button("Clear") {
                    pad.edit("Clear pad") { $0.active.replace() }
                    pad.fitTick += 1
                }
                .disabled(pad.art.active.isEmpty)
                .accessibilityIdentifier("pad-clear")
            }
            .font(.subheadline)
            PaintCanvas(session: pad, dropTarget: dropTarget, practice: true)
                .aspectRatio(pad.art.size.width / pad.art.size.height, contentMode: .fit)
                .overlay {
                    if pad.art.active.isEmpty {
                        Text("Draw here to try the tip")
                            .font(.footnote).foregroundStyle(.secondary)
                            .allowsHitTesting(false).accessibilityHidden(true)
                    }
                }
                .clipShape(.rect(cornerRadius: 12))
                .overlay {
                    RoundedRectangle(cornerRadius: 12).stroke(.white.opacity(0.12))
                        .allowsHitTesting(false).accessibilityHidden(true)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .padding(.horizontal, 14).padding(.bottom, 10)
    }

    private func settings(sidebar: Bool = false) -> some View {
        @Bindable var pad = pad
        return ScrollView {
            VStack(alignment: .leading, spacing: 13) {
                HStack {
                    Text(sidebar ? (response ? "Response" : "Stroke") : pad.tools.nib.rawValue).font(.title3.bold())
                        .accessibilityIdentifier(sidebar ? "brush-section" : "brush-name")
                    Spacer()
                    Button("Reset") {
                        if response { pad.tools.dynamics = BrushDynamics() }
                        else {
                            pad.tools.width = pad.tools.nib.width
                            let defaults = BrushSetup.initial(source.tool)
                            pad.tools.flow = defaults.flow
                            pad.tools.smoothing = defaults.smoothing
                        }
                    }
                    .font(.subheadline.weight(.medium))
                    .accessibilityIdentifier("brush-reset")
                }
                if !sidebar {
                    Picker("Brush controls", selection: $response) {
                        Text("Response").tag(true)
                        Text("Stroke").tag(false)
                    }
                    .pickerStyle(.segmented)
                    .accessibilityIdentifier("brush-controls")
                }
                if response {
                    slider("Pressure curve", id: "brush-firmness", value: $pad.tools.dynamics.firmness,
                           minimum: "Soft", maximum: "Firm")
                    slider("Speed taper", id: "brush-taper", value: $pad.tools.dynamics.taper,
                           minimum: "Uniform", maximum: "Strong")
                } else {
                    slider("Size", id: "brush-size", value: $pad.tools.width, range: 0.01...1)
                    slider("Opacity", id: "brush-flow", value: $pad.tools.flow, range: 0.01...1)
                    slider("Stabilization", id: "brush-smoothing", value: $pad.tools.smoothing)
                }
                illustration
                if !sidebar { savePreset }
                Text("Speed affects finger and Pencil strokes. Pressure requires a pressure-sensitive Apple Pencil. The pad uses white paint to show the tip and leaves your artwork untouched.")
                    .font(.footnote).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("brush-input-help")
            }
            .padding(16)
        }
        .scrollBounceBehavior(.basedOnSize)
    }

    private func slider(_ title: String, id: String, value: Binding<Double>,
                        range: ClosedRange<Double> = 0...1,
                        minimum: String = "", maximum: String = "") -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack {
                Text(title).font(.subheadline.weight(.medium))
                Spacer()
                Text("\(Int((value.wrappedValue * 100).rounded()))%")
                    .font(.subheadline.monospacedDigit()).foregroundStyle(.secondary)
                    .accessibilityIdentifier(id + "-readout")
            }
            Slider(value: value, in: range)
                .accessibilityLabel(title).accessibilityIdentifier(id)
            if !minimum.isEmpty {
                HStack {
                    Text(minimum)
                    Spacer()
                    Text(maximum)
                }.font(.caption).foregroundStyle(.secondary)
            }
        }
    }

    private var illustration: some View {
        let settings = pad.tools
        let image = PaintRenderer.image(BrushIllustration.size, scale: 2) { context in
            for ramp in [true, false] {
                PaintRenderer.draw(BrushIllustration.stroke(settings, pressureRamp: ramp), in: context)
            }
        }
        return VStack(alignment: .leading, spacing: 5) {
            Text("Examples").font(.caption.bold()).foregroundStyle(.secondary)
            Image(uiImage: image).resizable().scaledToFit()
                .background(Color(white: 0.055), in: RoundedRectangle(cornerRadius: 10))
                .accessibilityHidden(true)
            Text("Top · pressure changes    Bottom · fast stroke")
                .font(.caption).foregroundStyle(.secondary)
        }
    }
}
