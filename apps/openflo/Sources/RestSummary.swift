import SwiftUI

/// Echo the range selected during setup. No sleep measurement is implied.
struct RestSummary: View {
    let name: String
    let hours: Double?

    private var sleepRange: String {
        guard let hours else { return "Your routine" }
        if hours < 6 { return "Under 6 h" }
        if hours < 7 { return "6–7 h" }
        if hours <= 9 { return "7–9 h" }
        return "Over 9 h"
    }

    private var title: String {
        let first = name.split(whereSeparator: { $0.isWhitespace }).first.map(String.init) ?? ""
        return first.isEmpty ? "Make sleep part of your journal" : "\(first), make sleep part of your journal"
    }

    var body: some View {
        VStack(spacing: 0) {
            nightstand.background { ZStack { Color.night; SkyArt(night: true) } }
            VStack(spacing: 16) {
                Text(title).floHeading(25).fixedSize(horizontal: false, vertical: true)
                Text("You can log your sleep and how you feel the next day. Look back at both together to see how your routine changes over time.")
                    .font(.body).lineSpacing(3).fixedSize(horizontal: false, vertical: true)
            }
            .multilineTextAlignment(.center)
            .padding(.horizontal, 25).padding(.top, 24).padding(.bottom, 28)
        }
        .frame(maxWidth: .infinity)
    }

    private var nightstand: some View {
        ZStack {
            lamp.offset(x: -171, y: 56)
            Circle().stroke(.white.opacity(0.28), lineWidth: 10)
            Circle().trim(from: 0.04, to: 0.88)
                .stroke(.white, style: StrokeStyle(lineWidth: 10, lineCap: .round))
                .rotationEffect(.degrees(-24))
            VStack(spacing: 6) {
                Image(systemName: "moon.fill").font(.title2).foregroundStyle(Color(rose: 0xd2bdff))
                Text(sleepRange).font(.system(size: 28, weight: .bold, design: .rounded))
                Text("Typical night").font(.subheadline)
            }.foregroundStyle(.white)
            Image(systemName: "checkmark.circle.fill").font(.title)
                .symbolRenderingMode(.palette).foregroundStyle(.white, Color(rose: 0x069d73))
                .offset(x: -63, y: -70)
            note("bed.double.fill", "Sleep log", .lavender).rotationEffect(.degrees(-9)).offset(x: 79, y: -99)
            note("sun.max.fill", "Morning", .orange).rotationEffect(.degrees(8)).offset(x: 114, y: -42)
            ZStack {
                RoundedRectangle(cornerRadius: 28).fill(.white.opacity(0.13)).frame(width: 120, height: 136)
                ChargeGraphic(value: 76, size: 92, night: true).rotationEffect(.degrees(-20))
                Image(systemName: "book.fill").font(.system(size: 39))
                    .symbolRenderingMode(.palette).foregroundStyle(.white, Color.rose)
                    .rotationEffect(.degrees(12)).offset(x: 39, y: 19)
            }.offset(x: 104, y: 78)
        }
        .frame(width: 184, height: 184)
        .offset(x: -15, y: -12)
        .frame(maxWidth: .infinity, minHeight: 275)
        .clipped()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Typical night, \(sleepRange)")
        .accessibilityIdentifier("sleep-summary-range")
    }

    private func note(_ icon: String, _ text: String, _ tint: Color) -> some View {
        VStack(spacing: 3) {
            Image(systemName: icon).font(.caption.bold()).foregroundStyle(tint)
            Text(text).font(.system(size: 9, weight: .medium)).foregroundStyle(Color.night)
        }
        .frame(width: 73, height: 48).background(.white, in: .rect(cornerRadius: 6))
        .shadow(color: .black.opacity(0.15), radius: 5, y: 2)
    }

    private var lamp: some View {
        VStack(spacing: 0) {
            RoundedRectangle(cornerRadius: 18).frame(width: 77, height: 37)
            Rectangle().frame(width: 5, height: 105)
            Capsule().frame(width: 60, height: 9)
        }.foregroundStyle(Color(rose: 0x735898))
    }
}
