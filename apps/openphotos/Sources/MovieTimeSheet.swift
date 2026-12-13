import SwiftUI

struct MovieTimeSheet: View {
    let selection: MovieSelection
    let boundary: MovieSelection.Boundary
    let current: String
    let apply: (Double) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var input = ""
    @FocusState private var focused: Bool

    var body: some View {
        let seconds = selection.time(input, for: boundary)
        NavigationStack {
            VStack(alignment: .leading, spacing: 10) {
                TextField(current, text: $input)
                    .font(.system(.title, design: .rounded).monospacedDigit())
                    .keyboardType(.decimalPad).focused($focused)
                    .accessibilityLabel("\(boundary.rawValue) in seconds")
                    .accessibilityIdentifier("trim.time")
                    .padding(12).background(Color(.secondarySystemBackground), in: .rect(cornerRadius: 14))
                if !input.isEmpty && seconds == nil {
                    Text(boundary == .start ? "Enter a time before the end of the selection." :
                            "Enter a time after the start and within the original duration.")
                        .font(.footnote).foregroundStyle(.orange)
                } else {
                    Text("Enter seconds or paste a time such as 1:23.5. The current value is \(current).")
                        .font(.footnote).foregroundStyle(.secondary)
                }
            }.padding(24)
            .navigationTitle("Set \(boundary.rawValue) Time")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(role: .cancel) { dismiss() }.accessibilityIdentifier("trim.time.cancel")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(role: .confirm) {
                        if let seconds { apply(seconds); dismiss() }
                    }.disabled(seconds == nil).accessibilityIdentifier("trim.time.apply")
                }
            }
            .onAppear { focused = true }
        }
        .presentationDetents([.height(225), .large])
    }
}
