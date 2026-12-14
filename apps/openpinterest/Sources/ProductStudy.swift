import SwiftUI

/// Prices and dimensions describe imagined decor inspired by the public-domain
/// photos. They are independent of the actual objects and their photographers.
struct ProductStudy {
    let title: String
    let usd: Int
    let description: String
    let details: String

    static let catalog: [String: ProductStudy] = [
        "pin-l47": .init(title: "Blue hills porcelain vase", usd: 140,
                         description: "A tall silhouette with a flared lip. The painted hills wrap around a field of white.",
                         details: "32 cm tall · 13 cm wide. Pair with a few long branches or a single white bloom."),
        "pin-l27": .init(title: "Ochre slip vessel", usd: 85,
                         description: "A straight-sided vessel with a soft ochre ground and a dark rim.",
                         details: "19 cm tall · 14 cm wide. Use as a decorative pot for dried flowers."),
        "pin-l7": .init(title: "Tripod clay vessel", usd: 190,
                         description: "A sculptural form on three feet. Earthy tones and raised details bring out the texture.",
                         details: "24 cm tall · 22 cm wide. Set on a low plinth to see the carved handles."),
        "pin-f0": .init(title: "Arc reading lamp", usd: 94,
                         description: "An adjustable wall light for a corner with a small footprint. A tapered shade casts light over a book.",
                         details: "Shade diameter 18 cm · Arm length 64 cm. A light finish keeps the silhouette soft."),
        "pin-l56": .init(title: "Willow cane chair", usd: 295,
                          description: "A curved timber frame and woven cane seat soften a quiet corner.",
                          details: "97 cm tall · Seat height 46 cm. Combine with a plain linen cushion."),
        "pin-l16": .init(title: "Fan wicker chair", usd: 360,
                          description: "A woven statement chair with a high back and a circular seat.",
                          details: "148 cm tall · 99 cm wide. Leave space around its broad silhouette."),
        "pin-l23": .init(title: "Nightstand with a shelf", usd: 125,
                          description: "One drawer and a small open space for the book you’re reading.",
                          details: "48 cm tall · 39 cm wide. The open shelf works well with a small ceramic lamp.")
    ]
}

struct ProductStudySheet: View {
    let desk: DiscoveryDesk
    let pin: PhotoIdea
    let product: ProductStudy
    @State private var saving = false
    @State private var expanded = false
    @State private var detent: PresentationDetent = .fraction(0.49)
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(alignment: .firstTextBaseline) {
                        Text(product.title).font(.title3.bold()).accessibilityIdentifier("product-title")
                        Spacer()
                        Button { dismiss() } label: {
                            Image(systemName: "xmark").font(.system(size: 14, weight: .semibold))
                                .frame(width: 30, height: 30).background(Color.pinGray, in: Circle())
                        }
                        .accessibilityLabel("Close product details").accessibilityIdentifier("product-close")
                    }
                    Text(product.usd, format: .currency(code: "USD").precision(.fractionLength(2)))
                        .font(.headline).accessibilityIdentifier("product-price")
                    Text(product.description).font(.subheadline)
                    Button {
                        expanded.toggle()
                        if expanded { detent = .large }
                    } label: {
                        Label(expanded ? "Hide details" : "See details", systemImage: expanded ? "chevron.up" : "chevron.down")
                            .font(.subheadline.weight(.semibold))
                    }
                    .accessibilityIdentifier("product-details")
                    if expanded {
                        Text(product.details).font(.subheadline).accessibilityIdentifier("product-dimensions")
                    }
                    Text("Fictional listing · Sample price only")
                        .font(.footnote).foregroundStyle(.secondary).accessibilityIdentifier("product-sample")
                    Divider().padding(.vertical, 4)
                    Button {
                        dismiss()
                        desk.path.append(.creator(pin.curator))
                    } label: {
                        HStack(spacing: 10) {
                            PinAvatar(desk: desk, idea: pin, diameter: 39)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(pin.curator).font(.subheadline.weight(.semibold))
                                Text("Sample curator").font(.footnote).foregroundStyle(.secondary)
                            }
                            Spacer()
                            Image(systemName: "chevron.right").font(.caption.bold())
                        }.contentShape(Rectangle())
                    }.accessibilityIdentifier("product-curator")
                    if expanded {
                        PinPicture(desk: desk, pin: pin, full: true, fit: true)
                            .aspectRatio(pin.aspect, contentMode: .fit)
                            .frame(maxHeight: 320)
                            .clipShape(.rect(cornerRadius: 15))
                        CreditText(pin: pin)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 19).padding(.top, 21).padding(.bottom, 12)
            }
            .scrollBounceBehavior(.basedOnSize)
            HStack(spacing: 9) {
                if let url = pin.sourceURL {
                    Link(destination: url) {
                        Label("Photo source", systemImage: "arrow.up.right")
                            .minimumScaleFactor(0.82)
                    }.buttonStyle(.lightPin).accessibilityIdentifier("product-source")
                }
                let saved = desk.savedIDs.contains(pin.id)
                Button(saved ? "Saved" : "Save") { saving = true }
                    .buttonStyle(PinCapsuleStyle(ink: .white, color: saved ? .pinText : .pinRed,
                                                 height: 49, full: true))
                    .accessibilityIdentifier("product-save")
            }
            .padding(.horizontal, 17).padding(.vertical, 10)
        }
        .buttonStyle(.plain)
        .foregroundStyle(Color.pinText)
        .presentationDetents([.fraction(0.49), .large], selection: $detent)
        .presentationDragIndicator(.visible)
        .sheet(isPresented: $saving) { SavePicker(desk: desk, pin: pin.id, previous: nil) }
    }
}

struct ProductStudyBadge: View {
    let desk: DiscoveryDesk
    let pin: PhotoIdea
    @State private var presenting = false

    var body: some View {
        if let product = ProductStudy.catalog[pin.id] {
            Button { presenting = true } label: {
                Label("Sample item", systemImage: "tag.fill")
                    .font(.subheadline.bold())
                    .padding(.horizontal, 14).frame(minHeight: 44)
                    .background(.white.opacity(0.94), in: Capsule())
                    .shadow(color: .black.opacity(0.10), radius: 3)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("View sample item")
            .accessibilityIdentifier("product-open")
            .padding(13)
            .sheet(isPresented: $presenting) {
                ProductStudySheet(desk: desk, pin: pin, product: product)
            }
        }
    }
}
