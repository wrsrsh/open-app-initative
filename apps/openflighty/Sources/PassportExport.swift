import SwiftUI

/// Only the visual summary and the selected period's aggregate text are exportable.
struct PassportExport<Poster: View>: View {
    @Environment(\.dismiss) private var dismiss
    let summary: String
    @ViewBuilder let poster: () -> Poster
    @State private var mode = 0
    @State private var image: UIImage?
    @State private var failed = false

    var body: some View {
        NavigationStack {
            VStack(spacing: 14) {
                Picker("Format", selection: $mode) {
                    Text("Image").tag(0)
                    Text("Text").tag(1)
                }.pickerStyle(.segmented)
                if mode == 0 && !failed {
                    if let image {
                        ScrollView {
                            Image(uiImage: image).resizable().scaledToFit()
                                .clipShape(RoundedRectangle(cornerRadius: 21))
                                .accessibilityLabel("Passport image").accessibilityIdentifier("passport.image")
                        }
                    } else { ProgressView().frame(maxHeight: .infinity) }
                } else {
                    if failed && mode == 0 { Text("The image couldn’t be prepared. The text summary is available.") }
                    ScrollView {
                        Text(verbatim: summary).lineSpacing(8).textSelection(.enabled)
                            .font(.system(size: 18, design: .rounded)).frame(maxWidth: .infinity, alignment: .leading)
                            .padding(20).accessibilityIdentifier("passport.summary")
                    }.background(Color.white.opacity(0.09), in: RoundedRectangle(cornerRadius: 20))
                }
                Text("Only completed personal flights for the selected period are counted. No passenger or booking details are included.")
                    .font(.footnote).foregroundStyle(.secondary)
                if let image, mode == 0 {
                    let preview = Image(uiImage: image)
                    ShareLink(item: preview, preview: SharePreview("Flighty Passport", image: preview)) {
                        action("Share image")
                    }
                } else if mode == 1 || failed {
                    ShareLink(item: summary) { action("Share text") }
                }
            }.padding(18)
            .navigationTitle("Passport preview").navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Cancel") { dismiss() }.accessibilityIdentifier("passport.cancel") }
            .onAppear {
                let renderer = ImageRenderer(content: poster()
                    .environment(\.colorScheme, .dark).frame(width: 390).fixedSize(horizontal: false, vertical: true))
                renderer.scale = 3
                image = renderer.uiImage
                failed = image == nil
            }
        }
        .preferredColorScheme(.dark)
    }

    private func action(_ label: String) -> some View {
        Label(label, systemImage: "square.and.arrow.up").font(.headline)
            .frame(maxWidth: .infinity, minHeight: 50).foregroundStyle(.white)
            .background(Color.flightBlue, in: Capsule())
    }
}
