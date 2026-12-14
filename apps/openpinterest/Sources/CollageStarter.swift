import SwiftUI

struct CollageStarter: View {
    let desk: DiscoveryDesk
    let browse: () -> Void
    let templates: () -> Void
    @State private var preview = PageStarter.garden.page()

    var body: some View {
        GeometryReader { geo in
            let width = min(258, geo.size.width * 0.68, geo.size.height * 0.57)
            let height = width * 1.57
            let gap = max(0, (geo.size.width - width) / 2 - 9)
            ZStack {
                Button(action: templates) {
                    Color.clear
                        .frame(width: max(44, gap), height: height + 21)
                        .overlay(alignment: .trailing) {
                            PageCanvas(desk: desk, page: preview)
                                .frame(width: height * 0.76, height: height)
                                .clipShape(.rect(cornerRadius: 19))
                                .rotationEffect(.degrees(-8))
                                .offset(x: -height * 0.05)
                                .allowsHitTesting(false).accessibilityHidden(true)
                        }
                        .clipped()
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Browse editable templates")
                .accessibilityIdentifier("collage-templates")
                .position(x: gap / 2, y: geo.size.height / 2)

                Button(action: browse) {
                    cover(width: width, height: height)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Choose images")
                .accessibilityIdentifier("collage-start")
                .position(x: geo.size.width / 2, y: geo.size.height / 2)
            }
        }
    }

    private func cover(width: CGFloat, height: CGFloat) -> some View {
        ZStack {
            Color.white
            scrap("pin-l26", size: width * 0.69, cut: .torn)
                .rotationEffect(.degrees(-21)).position(x: width * 0.35, y: 0)
            scrap("pin-f18", size: width * 0.48, cut: .circle)
                .position(x: width * 0.92, y: height * 0.10)
            scrap("pin-l8", size: width * 0.40, cut: .arch)
                .rotationEffect(.degrees(10)).position(x: width * 0.32, y: height * 0.25)
            scrap("pin-f29", size: width * 0.31, cut: .circle)
                .rotationEffect(.degrees(-12)).position(x: width * 0.80, y: height * 0.30)
            Image(systemName: "sparkle")
                .font(.system(size: width * 0.18, weight: .semibold))
                .foregroundStyle(Color(pin: 0xFBCC33))
                .rotationEffect(.degrees(-15))
                .position(x: width * 0.10, y: height * 0.20)
            Text("Make your\nfirst collage")
                .font(.system(size: width * 0.138, weight: .bold))
                .tracking(-width * 0.004).minimumScaleFactor(0.65)
                .multilineTextAlignment(.leading).lineLimit(2)
                .frame(width: width * 0.87, alignment: .leading)
                .position(x: width * 0.51, y: height * 0.568)
            scrap("pin-l1", size: width * 0.63, cut: .circle)
                .position(x: width * 0.22, y: height * 0.96)
            scrap("pin-l34", size: width * 0.53, cut: .arch)
                .rotationEffect(.degrees(16)).position(x: width * 0.90, y: height * 0.93)
            Image(systemName: "asterisk")
                .font(.system(size: width * 0.17, weight: .heavy))
                .foregroundStyle(Color(pin: 0xE62976))
                .rotationEffect(.degrees(17))
                .position(x: width * 0.61, y: height * 0.84)
        }
        .frame(width: width, height: height)
        .clipShape(.rect(cornerRadius: 20))
        .shadow(color: .black.opacity(0.055), radius: 7)
    }

    @ViewBuilder
    private func scrap(_ id: String, size: CGFloat, cut: ImageShape) -> some View {
        if let pin = desk.pin(id) {
            PinPicture(desk: desk, pin: pin)
                .frame(width: size, height: size * (cut == .circle ? 1 : 1.3))
                .clipShape(PaperMask(cut: cut))
        }
    }
}

struct StarterGallery: View {
    let desk: DiscoveryDesk
    let choose: (PageStarter) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var examples = PageStarter.allCases.map { $0.page() }

    var body: some View {
        NavigationStack {
            ScrollView {
                Text("Choose a layout, then move the photos and change the caption. Each layer is yours to edit.")
                    .font(.subheadline).multilineTextAlignment(.center).foregroundStyle(.secondary)
                    .frame(maxWidth: 360).padding(.bottom, 14)
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 148, maximum: 265), spacing: 15)], spacing: 22) {
                    ForEach(PageStarter.allCases.indices, id: \.self) { index in
                        let starter = PageStarter.allCases[index]
                        Button { choose(starter) } label: {
                            VStack(alignment: .leading, spacing: 7) {
                                PageCanvas(desk: desk, page: examples[index])
                                    .aspectRatio(0.76, contentMode: .fit)
                                    .clipShape(.rect(cornerRadius: 16))
                                    .allowsHitTesting(false).accessibilityHidden(true)
                                Text(starter.rawValue).font(.headline)
                                Text("\(examples[index].pieces.count) editable layers")
                                    .font(.footnote).foregroundStyle(.secondary)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(starter.rawValue)
                        .accessibilityValue("\(examples[index].pieces.count) editable layers")
                        .accessibilityIdentifier("starter-\(index)")
                    }
                }
            }
            .padding(.horizontal, 15)
            .navigationTitle("Collage templates")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Cancel") { dismiss() } }
        }
    }
}
