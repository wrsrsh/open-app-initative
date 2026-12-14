import SwiftUI

struct TravelerBadge: View {
    let person: String
    let size: CGFloat

    private var initials: String {
        person.split(whereSeparator: \.isWhitespace).prefix(2).compactMap(\.first)
            .map { String($0).uppercased() }.joined()
    }

    private var colors: [Color] {
        let options: [[Color]] = [[.orange, .pink], [.teal, .indigo], [.purple, .pink],
                                  [.mint, .teal], [.blue, .indigo], [.orange, .red]]
        let key = person.lowercased().utf8.reduce(0) { ($0 * 31 + Int($1)) % options.count }
        return options[key]
    }

    var body: some View {
        ZStack {
            Circle().fill(LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing))
            Text(initials).font(.system(size: size * 0.39, weight: .bold, design: .rounded))
                .foregroundStyle(.white).shadow(color: .black.opacity(0.24), radius: 1, y: 1)
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}
