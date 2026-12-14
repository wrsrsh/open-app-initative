import SwiftUI

struct PracticeShelf: View {
    @ObservedObject var academy: Academy
    @Environment(\.dynamicTypeSize) private var typeSize
    let banner: Color

    private var columns: [GridItem] {
        Array(repeating: GridItem(.flexible(), spacing: 23), count: typeSize.isAccessibilitySize ? 1 : 2)
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                HStack(spacing: 10) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Math practice")
                            .font(.system(.title, design: .rounded, weight: .black))
                            .accessibilityAddTraits(.isHeader)
                        Text("Add numbers, spot patterns and count change.")
                            .font(.system(.body, design: .rounded, weight: .medium))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 0)
                    if !typeSize.isAccessibilitySize {
                        Pip(bright: true).frame(width: 102)
                            .overlay(alignment: .bottomLeading) {
                                Image(systemName: "plus").font(.system(size: 18, weight: .black))
                                    .foregroundStyle(.white).frame(width: 35, height: 35)
                                    .background(Color.indigo, in: RoundedRectangle(cornerRadius: 10))
                                    .rotationEffect(.degrees(-12))
                            }
                            .accessibilityHidden(true)
                    }
                }
                .frame(maxWidth: 660, alignment: .leading)
                .padding(.horizontal, 24).padding(.top, 7).padding(.bottom, 22)
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .background(banner)

                VStack(alignment: .leading, spacing: 24) {
                    LazyVGrid(columns: columns, spacing: 28) {
                        ForEach(Array(ExtraMode.allCases.enumerated()), id: \.offset) { index, item in
                            if item != .music { practiceCard(item, index: index) }
                        }
                    }
                    Text("Music").font(.system(.title2, design: .rounded, weight: .black))
                        .accessibilityAddTraits(.isHeader)
                    music
                }
                .frame(maxWidth: 490)
                .padding(.horizontal, 24).padding(.vertical, 30)
            }
        }
        .accessibilityIdentifier("practice.shelf")
    }

    private func record(_ item: ExtraMode) -> String {
        guard let best = academy.learner.activityScores[item.rawValue] else { return "New activity" }
        return "Best \(best) out of 5"
    }

    private func practiceCard(_ item: ExtraMode, index: Int) -> some View {
        Button { academy.activity = item } label: {
            VStack(spacing: 13) {
                RoundedRectangle(cornerRadius: 16)
                    .fill(.white)
                    .aspectRatio(1.04, contentMode: .fit)
                    .background(RoundedRectangle(cornerRadius: 16).fill(Color.outline).offset(y: 4))
                    .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(Color.outline, lineWidth: 2))
                    .overlay { VocabularyArt(practice: item).padding(18) }
                    .frame(maxWidth: 220)
                VStack(spacing: 4) {
                    Text(item.rawValue)
                        .font(.system(.headline, design: .rounded, weight: .bold))
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                    if let best = academy.learner.activityScores[item.rawValue] {
                        Text("Best \(best)/5").font(.subheadline.bold()).foregroundStyle(.secondary)
                    }
                }
            }
            .frame(maxWidth: .infinity).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(item.rawValue)
        .accessibilityValue(record(item))
        .accessibilityIdentifier("play.\(index)")
    }

    private var music: some View {
        Button { academy.activity = .music } label: {
            HStack(spacing: 14) {
                VocabularyArt(practice: .music).frame(width: 58, height: 48)
                VStack(alignment: .leading, spacing: 3) {
                    Text(ExtraMode.music.rawValue)
                    Text(record(.music)).font(.subheadline).foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").foregroundStyle(.secondary)
            }
            .multilineTextAlignment(.leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(ChoiceStyle(selected: false))
        .accessibilityLabel(ExtraMode.music.rawValue)
        .accessibilityValue(record(.music))
        .accessibilityIdentifier("play.music")
    }
}
