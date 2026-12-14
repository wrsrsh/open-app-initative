import SwiftUI

struct HexColorEntry: View {
    let current: Pigment
    let apply: (Pigment) -> Void
    @State private var entry = ""
    @FocusState private var focused: Bool
    @Environment(\.dismiss) private var dismiss

    private var next: Pigment? { Pigment(hex: entry) }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    HStack(spacing: 9) {
                        preview("Current", current)
                        preview("New", next)
                    }
                    HStack {
                        TextField("RRGGBB", text: $entry)
                            .font(.title3.monospaced())
                            .textInputAutocapitalization(.characters)
                            .autocorrectionDisabled().keyboardType(.asciiCapable)
                            .submitLabel(.done).focused($focused)
                            .onSubmit { confirm() }
                            .accessibilityLabel("Hexadecimal color")
                            .accessibilityIdentifier("hex-entry")
                        if !entry.isEmpty {
                            Button { entry = ""; focused = true } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .font(.title3).foregroundStyle(.secondary)
                                    .frame(width: 40, height: 40)
                            }
                            .accessibilityLabel("Clear value")
                            .accessibilityIdentifier("hex-clear")
                        }
                    }
                    .frame(minHeight: 52)
                    .padding(.leading, 14).padding(.trailing, 5)
                    .background(.white.opacity(0.09), in: RoundedRectangle(cornerRadius: 12))
                    Text(entry.isEmpty || next != nil
                         ? "Enter three or six digits. The # is optional."
                         : "Use three or six hexadecimal digits from 0–9 and A–F.")
                        .font(.subheadline)
                        .foregroundStyle(entry.isEmpty || next != nil ? Color.secondary : .orange)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("hex-guidance")
                }.padding(20)
            }
            .scrollBounceBehavior(.basedOnSize)
            .navigationTitle("Hexadecimal")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }.accessibilityIdentifier("hex-cancel")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Apply") { confirm() }
                        .disabled(next == nil).accessibilityIdentifier("hex-apply")
                }
            }
        }
        .onAppear { focused = true }
        .presentationDetents([.height(360), .large])
        .preferredColorScheme(.dark)
    }

    private func confirm() {
        guard let next else { return }
        apply(next)
        dismiss()
    }

    private func preview(_ title: String, _ pigment: Pigment?) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            Text(title).font(.footnote.weight(.medium)).foregroundStyle(.secondary)
            RoundedRectangle(cornerRadius: 10)
                .fill(pigment?.color ?? Color(white: 0.17))
                .frame(height: 58)
                .overlay(RoundedRectangle(cornerRadius: 10).stroke(.white.opacity(0.16)))
            Text(pigment.map { "#" + $0.hex } ?? "—")
                .font(.subheadline.monospaced())
                .accessibilityIdentifier(title == "New" ? "hex-preview" : "hex-original")
        }
    }
}
