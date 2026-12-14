import SwiftUI

struct FlightShare: View {
    @Environment(\.dismiss) private var dismiss
    let brief: FlightBrief
    @State private var copied = false

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 17) {
                HStack(spacing: 12) {
                    Image(systemName: "airplane").font(.title3).foregroundStyle(.white)
                        .frame(width: 43, height: 43).background(Color.flightBlue, in: Circle())
                    VStack(alignment: .leading, spacing: 4) {
                        Text(brief.title).font(.headline)
                        Text(brief.count == 1 ? "1 flight" : "\(brief.count) flights")
                            .font(.subheadline).foregroundStyle(.secondary).accessibilityIdentifier("share.count")
                    }
                }
                ScrollView {
                    Text(verbatim: brief.text).textSelection(.enabled)
                        .font(.system(size: 16, design: .rounded)).lineSpacing(5)
                        .frame(maxWidth: .infinity, alignment: .leading).padding(17).accessibilityIdentifier("share.content")
                }
                .background(Color.flightBackground, in: RoundedRectangle(cornerRadius: 18))
                Label("Only the text above is included. Passenger names, booking codes, seats and notes stay private.",
                      systemImage: "lock.fill").font(.footnote).foregroundStyle(.secondary)
                HStack(spacing: 13) {
                    Button {
                        UIPasteboard.general.setItems([["public.utf8-plain-text": brief.text]], options: [.localOnly: true])
                        copied = true
                    } label: {
                        Label(copied ? "Copied" : "Copy", systemImage: copied ? "checkmark" : "doc.on.doc")
                            .frame(minWidth: 80, minHeight: 31)
                    }.buttonStyle(.bordered).accessibilityIdentifier("share.copy")
                    ShareLink(item: brief.text) {
                        Label("Share", systemImage: "square.and.arrow.up").frame(maxWidth: .infinity, minHeight: 31)
                    }.buttonStyle(.borderedProminent).accessibilityIdentifier("share.system")
                }
            }.padding(.horizontal, 21).padding(.vertical, 19)
            .navigationTitle("Share preview").navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Cancel") { dismiss() }.accessibilityIdentifier("share.close") }
        }
    }
}
