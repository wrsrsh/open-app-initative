import SwiftUI

extension Book {
    static let poems: [Book] = [
        Book("daffodils", "Daffodils", "William Wordsworth", "Poetry", nil, 0x1E7257,
             "A solitary walker sees the edge of a lake turn to gold. Long after the walk, the sight of a thousand flowers returns in a quiet room.",
             kind: .audio, narrator: "Aldon Hynes"),
        Book("dover", "Dover Beach", "Matthew Arnold", "Poetry", nil, 0x274462,
             "Listen for pebbles moving in the tide. From a lit window overlooking the Channel, a voice asks a companion to stay close.",
             kind: .audio, narrator: "Catharine Eastman"),
        Book("shadow", "My Shadow", "Robert Louis Stevenson", "Poetry", nil, 0x4D2C79,
             "A child’s most faithful companion has a puzzling habit of growing very tall and then vanishing altogether.",
             kind: .audio, narrator: "Henry Frigon"),
        Book("kingfishers", "As Kingfishers Catch Fire", "Gerard Manley Hopkins", "Poetry", nil, 0x156683,
             "A flash of color, the echo of a stone in a well and the voice of a bell invite us to listen for what makes each thing itself.",
             kind: .audio, narrator: "Dave Foss"),
        Book("kubla", "Kubla Khan", "Samuel Taylor Coleridge", "Poetry", nil, 0x81363A,
             "A dome rises above an underground river in this fragment of a dream. The sound of a distant instrument turns the poem toward its own making.",
             kind: .audio, narrator: "Peter Yearsley"),
        Book("rose", "The Last Rose of Summer", "Thomas Moore", "Poetry", nil, 0x933C57,
             "A final rose blooms among fallen petals. A visitor to the garden considers the cost of outliving one’s friends.",
             kind: .audio, narrator: "Peter Yearsley"),
        Book("beauty", "I Died for Beauty, but Was Scarce", "Emily Dickinson", "Poetry", nil, 0x423A67,
             "Two strangers discover a kinship in the dark. Their brief exchange ends as the moss reaches their names.",
             kind: .audio, narrator: "Annie Coleman Rothenberg"),
        Book("abou", "Abou Ben Adhem", "Leigh Hunt", "Poetry", nil, 0x8C4E16,
             "A sleeping man wakes to find an angel keeping a list by moonlight. The simple question he asks brings a surprise on the following night.",
             kind: .audio, narrator: "Peter Yearsley")
    ]

    var poemLength: String? {
        switch id {
        case "daffodils": "1 min 48 sec"
        case "dover": "2 min 34 sec"
        case "shadow": "1 min 36 sec"
        case "kingfishers": "1 min 40 sec"
        case "kubla": "3 min 39 sec"
        case "rose": "1 min 29 sec"
        case "beauty": "1 min 10 sec"
        case "abou": "1 min 48 sec"
        default: nil
        }
    }
}

struct PoetryCover: View {
    let book: Book
    let width: CGFloat

    private var symbol: String {
        switch book.id {
        case "daffodils": "sun.max.fill"
        case "dover": "water.waves"
        case "shadow": "figure.walk"
        case "kingfishers": "bird.fill"
        case "kubla": "moon.stars.fill"
        case "rose": "leaf.fill"
        case "beauty": "sparkles"
        case "abou": "book.closed.fill"
        default: "quote.opening"
        }
    }
    private var warm: Bool { ["daffodils", "abou", "rose", "kubla"].contains(book.id) }

    private var illustrated: Bool {
        ["daffodils", "dover", "shadow", "kingfishers"].contains(book.id)
    }
    private var displayTitle: String {
        switch book.id {
        case "dover": "Dover Beach"
        case "shadow": "MY SHADOW"
        case "kingfishers": "As Kingfishers\nCatch Fire"
        default: book.title
        }
    }

    @ViewBuilder var body: some View {
        if illustrated {
            let bright = book.id == "kingfishers"
            ZStack {
                VerseScene(id: book.id)
                VStack(spacing: 0) {
                    Text(displayTitle)
                        .font(.system(size: width * (bright ? 0.105 : 0.125), weight: .black,
                                      design: book.id == "shadow" ? .default : .serif))
                        .tracking(width * (book.id == "shadow" ? -0.004 : -0.002))
                        .minimumScaleFactor(0.53).lineLimit(bright ? 2 : 1)
                        .foregroundStyle(bright ? Color.white : Color(rgb: 0x172E38))
                        .frame(height: width * 0.255)
                    Spacer(minLength: 0)
                    Text(book.author.uppercased())
                        .font(.system(size: width * 0.057, weight: .semibold))
                        .tracking(width * 0.005).lineLimit(1).minimumScaleFactor(0.6)
                        .foregroundStyle(Color(rgb: 0xFFEFD5))
                        .frame(height: width * 0.13)
                }
                .padding(.horizontal, width * 0.055).multilineTextAlignment(.center)
            }
            .frame(width: width, height: width)
        } else { anthology }
    }

    @ViewBuilder private var anthology: some View {
        let ink = warm ? Color(rgb: 0xFFE6A4) : Color(rgb: 0xDFEFF5)
        let isWave = book.id == "dover" || book.id == "shadow"
        ZStack {
            LinearGradient(colors: [book.tint, book.tint.mix(with: .black, by: 0.32)],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
            Canvas { context, size in
                let center = CGPoint(x: size.width / 2, y: size.height * 0.62)
                for i in 0..<16 {
                    let radius = width * (0.165 + CGFloat(i) * 0.035)
                    let ellipse = CGRect(x: center.x - radius, y: center.y - radius,
                                         width: radius * 2, height: radius * 2)
                    let alpha = Double(16 - i) / 55
                    context.stroke(Path(ellipseIn: ellipse), with: .color(ink.opacity(alpha)), lineWidth: width / 230)
                }
            }.clipped()
            Image(systemName: symbol)
                .font(.system(size: width * (isWave ? 0.16 : 0.19), weight: .light))
                .foregroundStyle(ink).offset(y: 0.12 * width)
            VStack(spacing: width * 0.01) {
                Text("SPOKEN VERSE").font(.system(size: width * 0.033, weight: .medium))
                    .tracking(width * 0.012).foregroundStyle(ink)
                Text(book.title).font(.system(size: width * 0.115, weight: .bold, design: .serif))
                    .lineLimit(2).minimumScaleFactor(0.5).foregroundStyle(.white)
                    .frame(maxHeight: width * 0.27)
                Spacer(minLength: 0)
                Text(book.author).font(.system(size: width * 0.065, weight: .bold, design: .serif))
                    .lineLimit(1).minimumScaleFactor(0.6).foregroundStyle(ink)
            }.multilineTextAlignment(.center).padding(width * 0.066)
        }
        .frame(width: width, height: width).clipped()
    }
}
