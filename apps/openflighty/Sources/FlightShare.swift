import SwiftUI

/// First-use explanation for the departure map. Opening the card shows
/// exactly the same local preview as the flight's Share button.
struct DepartureShareTip: View {
    let preview: () -> Void
    let dismiss: () -> Void
    private let ink = Color(red: 0.0, green: 0.40, blue: 0.81)

    var body: some View {
        HStack(alignment: .top, spacing: 0) {
            Button(action: preview) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Share your flight").font(.subheadline.bold())
                    Text("Preview a snapshot of your route and times. Booking details stay private.")
                        .font(.footnote).fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .multilineTextAlignment(.leading)
                .padding(.leading, 15).padding(.vertical, 12)
                .contentShape(Rectangle())
            }
            .accessibilityIdentifier("share.tip")
            Button(action: dismiss) {
                Image(systemName: "xmark").font(.caption.weight(.medium))
                    .frame(width: 44, height: 44).contentShape(Rectangle())
            }
            .accessibilityLabel("Dismiss sharing tip")
            .accessibilityIdentifier("share.tip.dismiss")
        }
        .buttonStyle(.plain)
        .foregroundStyle(.white)
        .background(ink, in: RoundedRectangle(cornerRadius: 16))
        .background(alignment: .bottomLeading) {
            RoundedRectangle(cornerRadius: 2).fill(ink).frame(width: 17, height: 17)
                .rotationEffect(.degrees(45)).offset(x: 39, y: 6)
        }
        .shadow(color: .black.opacity(0.10), radius: 9, y: 4)
    }
}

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
