import SwiftUI

struct SignatureShelf: View {
    @Environment(Library.self) private var library
    @Environment(\.dismiss) private var dismiss
    @State private var arranging = false
    @State private var drawing = false
    @State private var pending: [[CGPoint]]?
    @State private var removing: SavedSignature?
    @State private var failed = false
    let use: ([[CGPoint]]) -> Void

    private var items: [SavedSignature] { library.state.savedSignatures ?? [] }

    var body: some View {
        VStack(spacing: 6) {
            if items.isEmpty {
                Text("No Saved Signatures")
                    .font(.subheadline).foregroundStyle(.secondary).padding(.vertical, 14)
            } else {
                ScrollView {
                    VStack(spacing: 0) {
                        ForEach(Array(items.enumerated()), id: \.element.id) { index, stroke in
                            row(stroke, number: index + 1)
                        }
                    }
                }
                .frame(height: min(240, CGFloat(items.count * 66)))
            }
            Divider()
            if arranging {
                HStack {
                    Button("New Signature", systemImage: "plus") { drawing = true }
                        .accessibilityIdentifier("signature.new")
                    Spacer()
                    Button("Done") {
                        if items.isEmpty { dismiss() }
                        else { arranging = false }
                    }
                    .accessibilityIdentifier("signature.arranged")
                }
                .padding(.horizontal, 6).frame(minHeight: 42)
            } else {
                Button("Add or Remove Signature") { arranging = true }
                    .frame(minHeight: 42)
                    .accessibilityIdentifier("signature.manage")
            }
        }
        .padding(10).frame(width: 252)
        .font(.subheadline.weight(.medium))
        .presentationCompactAdaptation(.popover)
        .sheet(isPresented: $drawing, onDismiss: {
            if let strokes = pending {
                use(strokes)
                dismiss()
            }
        }) {
            SignatureDraft { pending = $0 }.presentationDetents([.medium, .large])
        }
        .confirmationDialog("Remove Saved Signature?", isPresented: Binding(
            get: { removing != nil },
            set: { if !$0 { removing = nil } }
        ), titleVisibility: .visible, presenting: removing) { target in
            Button("Remove Signature", role: .destructive) {
                if !library.change({ $0.savedSignatures?.removeAll { $0.id == target.id } }) { failed = true }
            }
            Button("Cancel", role: .cancel) {}
        } message: { _ in
            Text("Photos that already include this signature will keep it.")
        }
        .alert("Couldn’t remove the signature", isPresented: $failed) { Button("OK") {} }
    }

    private func row(_ drawing: SavedSignature, number: Int) -> some View {
        HStack(spacing: 6) {
            Button {
                use(drawing.paths(in: CGRect(x: 0, y: 0, width: 600, height: 300)))
                dismiss()
            } label: {
                Canvas { context, size in
                    let area = CGRect(origin: .zero, size: size).insetBy(dx: 12, dy: 9)
                    for stroke in drawing.paths(in: area) {
                        guard let first = stroke.first else { continue }
                        var trace = Path()
                        trace.move(to: first)
                        for point in stroke.dropFirst() { trace.addLine(to: point) }
                        context.stroke(trace, with: .color(.primary),
                                       style: StrokeStyle(lineWidth: 1.7, lineCap: .round, lineJoin: .round))
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Use signature \(number)")
            .accessibilityIdentifier("signature.use.\(number)")
            .disabled(arranging)
            if arranging {
                Button(role: .destructive) { removing = drawing } label: {
                    Image(systemName: "minus.circle.fill").font(.title2).frame(width: 42, height: 44)
                }
                .accessibilityLabel("Delete signature \(number)")
                .accessibilityIdentifier("signature.remove.\(number)")
            }
        }
        .frame(height: 66)
    }
}
