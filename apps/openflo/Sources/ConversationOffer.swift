import SwiftUI

struct ConversationOffer: View {
    @State private var showingCards = false

    var body: some View {
        VStack(spacing: 25) {
            VStack(alignment: .leading, spacing: 12) {
                ConnectionArt()
                    .frame(maxWidth: .infinity).frame(height: 182)
                    .accessibilityHidden(true)
                Text("A closer conversation, at your own pace")
                    .floHeading(29).fixedSize(horizontal: false, vertical: true)
                Text("A set of prompts about intimacy and connection.")
                    .font(.callout).foregroundStyle(.white.opacity(0.88))
                    .fixedSize(horizontal: false, vertical: true)
                VStack(alignment: .leading, spacing: 13) {
                    Label("Talk about what feels comfortable", systemImage: "bubble.left.and.bubble.right")
                    Label("Make room for boundaries", systemImage: "heart")
                    Label("Choose when to pause", systemImage: "pause.circle")
                }.font(.subheadline).padding(.vertical, 7)
            }
            .foregroundStyle(.white).padding(17).frame(maxWidth: .infinity, alignment: .leading)
            .background(LinearGradient(colors: [Color(rose: 0x241726), Color(rose: 0x52263a), Color(rose: 0x301927)],
                                       startPoint: .topLeading, endPoint: .bottomTrailing), in: .rect(cornerRadius: 22))
            VStack(spacing: 6) {
                HStack(spacing: 10) {
                    Text("6 CARDS").font(.caption.bold()).padding(.horizontal, 10).padding(.vertical, 5)
                        .foregroundStyle(Color.night).background(Color(rose: 0xffeab6), in: .rect(cornerRadius: 6))
                    Text("Free sample").font(.title2.bold())
                }
                Button("Preview a conversation card") { showingCards = true }
                    .foregroundStyle(Color.raspberry).font(.subheadline.bold())
                    .frame(minHeight: 40).accessibilityIdentifier("conversation-sample")
            }
        }
        .sheet(isPresented: $showingCards) { ConversationSampler() }
    }
}

private struct ConnectionArt: View {
    var body: some View {
        GeometryReader { bounds in
            let w = bounds.size.width
            let h = bounds.size.height
            ZStack {
                Circle().fill(Color(rose: 0xff9a84).opacity(0.13))
                    .frame(width: h * 0.85).offset(x: w * 0.28, y: -h * 0.15)
                Path { path in
                    func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
                        CGPoint(x: w * x, y: h * y)
                    }
                    path.move(to: point(-0.1, 0.17))
                    path.addCurve(to: point(0.59, 0.74), control1: point(0.25, 0.99), control2: point(0.57, -0.16))
                    path.addCurve(to: point(0.40, 0.84), control1: point(0.61, 1.18), control2: point(0.41, 0.44))
                    path.addCurve(to: point(0.91, 0.26), control1: point(0.39, 0.03), control2: point(0.69, 1.05))
                }
                .stroke(LinearGradient(colors: [.rose, Color(rose: 0xff985f), .white], startPoint: .leading,
                                       endPoint: .trailing), style: StrokeStyle(lineWidth: 2.2, lineCap: .round))
                Bloom(shade: Color(rose: 0xff835e), petals: 9).frame(width: 92, height: 92)
                    .rotationEffect(.degrees(-20)).offset(x: w * 0.29, y: -h * 0.15)
                Image(systemName: "heart.fill").font(.system(size: 38))
                    .foregroundStyle(Color(rose: 0xffffcb)).offset(x: w * 0.29, y: -h * 0.15)
                ForEach(0..<5, id: \.self) { i in
                    Image(systemName: "sparkle").font(.system(size: CGFloat(7 + i * 2)))
                        .foregroundStyle(Color(rose: 0xffbf8d))
                        .position(x: w * [0.13, 0.47, 0.93, 0.66, 0.2][i],
                                  y: h * [0.74, 0.13, 0.71, 0.89, 0.23][i])
                }
            }.frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}

private struct ConversationSampler: View {
    @Environment(\.dismiss) private var dismiss
    @State private var index = 0
    private let cards = [
        "When do you feel most listened to?",
        "What is a small gesture that makes you feel close to someone?",
        "What helps you say when something is uncomfortable?",
        "How would you like to ask for a pause?",
        "Which boundaries would you like someone to ask you about?",
        "What could we make more time for this week?"
    ]

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                ScrollView {
                    VStack(spacing: 28) {
                        ConnectionArt().frame(height: 148).accessibilityHidden(true)
                        Text("Card \(index + 1) of \(cards.count)").font(.subheadline.bold())
                        Text(cards[index]).floHeading(28).multilineTextAlignment(.center)
                            .frame(maxWidth: .infinity, minHeight: 140)
                            .accessibilityIdentifier("conversation-question")
                    }.foregroundStyle(.white).padding(24)
                        .background(Color(rose: 0x3c2030), in: .rect(cornerRadius: 24)).padding(18)
                    Text("You can skip any question. No answers are collected.").font(.footnote)
                        .foregroundStyle(.secondary).multilineTextAlignment(.center).padding(.horizontal, 22)
                }
                HStack {
                    Button("Back") { index = max(0, index - 1) }.disabled(index == 0)
                        .accessibilityIdentifier("conversation-back").frame(minWidth: 80, minHeight: 44)
                    Spacer()
                    FloAction(index + 1 == cards.count ? "Start over" : "Next card",
                              id: "conversation-next", compact: true) { index = (index + 1) % cards.count }
                }.padding(20)
            }
            .navigationTitle("Conversation cards").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }.accessibilityIdentifier("conversation-done")
                }
            }
        }
    }
}
