import SwiftUI

/// Daily actions stay within thumb reach, separate from the scrolling shelves.
struct DailyActions: View {
    let item: Practice
    @EnvironmentObject private var store: PracticeStore
    @Environment(\.dynamicTypeSize) private var textSize
    @State private var shown = false
    @State private var playOnClose = false

    private var saved: Bool { store.journal.favorites.contains(item.id) }
    private var pinned: Bool { store.journal.pinned.contains(item.id) }

    var body: some View {
        Button { shown = true } label: {
            Image(systemName: "ellipsis").font(.system(size: 13, weight: .heavy))
                .frame(width: 29, height: 29)
                .background(.white.opacity(0.76), in: Circle())
                .frame(width: 44, height: 44).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("More options for \(item.title)")
        .accessibilityIdentifier("options-" + item.id)
        .sheet(isPresented: $shown, onDismiss: {
            if playOnClose {
                playOnClose = false
                store.begin(item)
            }
        }) {
            ScrollView {
                VStack(spacing: 7) {
                    ShareLink(item: "\(item.title) • \(item.detail)\n\(item.about)\nOpenHeadspace") {
                        HStack(spacing: 18) {
                            Image(systemName: "square.and.arrow.up").font(.title3)
                            VStack(alignment: .leading, spacing: 3) {
                                Text("Share").font(.display(17))
                                Text("Share this practice").font(.subheadline).foregroundStyle(.secondary)
                            }
                            Spacer()
                        }.padding(.vertical, 12).contentShape(Rectangle())
                    }.buttonStyle(.plain).accessibilityIdentifier("daily-share")
                    Divider()
                    HStack {
                        option("Play", "play.fill") {
                            playOnClose = true
                        }
                        option(saved ? "Remove from Favorites" : "Add to Favorites", saved ? "heart.fill" : "heart") {
                            store.journal.toggleFavorite(item.id)
                        }
                        option(pinned ? "Remove from Downloads" : "Save to Downloads", pinned ? "checkmark.circle.fill" : "arrow.down.to.line") {
                            store.journal.togglePin(item.id)
                        }
                    }
                }
                .foregroundStyle(Color.ink)
                .padding(.horizontal, 31).padding(.top, 13)
            }
            .scrollBounceBehavior(.basedOnSize)
            .presentationDetents([.height(textSize.isAccessibilitySize ? 310 : 184), .medium])
            .presentationDragIndicator(.visible)
            .presentationBackground(.white)
            .accessibilityAction(.escape) { shown = false }
        }
    }

    private func option(_ title: String, _ symbol: String, perform: @escaping () -> Void) -> some View {
        Button {
            perform()
            shown = false
        } label: {
            VStack(spacing: 5) {
                Image(systemName: symbol).font(.title3)
                Text(symbol == "play.fill" ? "Play" : (symbol.hasPrefix("heart") ? (saved ? "Favorited" : "Favorite") : (pinned ? "Saved" : "Download")))
                    .font(.caption)
            }
            .frame(maxWidth: .infinity, minHeight: 57)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
    }
}
