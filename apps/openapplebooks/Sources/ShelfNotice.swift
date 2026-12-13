import SwiftUI

/// A new identity restarts dismissal even for two quick additions to the same shelf.
struct ShelfNotice: Identifiable {
    let id = UUID()
    let title: String
    var symbol = "checkmark.circle.fill"
    var detail: String?
    var acknowledgment = false

    static var added: Self { Self(title: "Added", symbol: "checklist.checked",
        detail: "This book is now in Want to Read on Home.", acknowledgment: true) }

    static func suggestions(_ direction: Int) -> Self {
        switch direction {
        case 1: Self(title: "Suggest More", symbol: "hand.thumbsup", detail: "You’ll see more books like this on Home.")
        case -1: Self(title: "Suggest Less", symbol: "hand.thumbsdown", detail: "You’ll see fewer books like this on Home.")
        default: Self(title: "Preference removed")
        }
    }
}

struct ShelfNoticeView: View {
    @Environment(Bookshelf.self) private var shelf
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    let notice: ShelfNotice

    private var announcement: String { [notice.title, notice.detail].compactMap { $0 }.joined(separator: ". ") }

    private func clear() {
        guard shelf.notification?.id == notice.id else { return }
        withAnimation(reduceMotion ? nil : .easeOut(duration: 0.16)) { shelf.notification = nil }
    }

    var body: some View {
        Button(action: clear) {
            VStack(spacing: 10) {
                Image(systemName: notice.symbol).font(.system(size: 56, weight: .regular))
                    .foregroundStyle(.secondary).padding(.bottom, 8)
                Text(notice.title).font(.system(.title3, design: .serif, weight: .bold))
                if let detail = notice.detail {
                    Text(detail).font(.subheadline.weight(.medium))
                }
                if notice.acknowledgment {
                    Text("Got It").textCase(.uppercase).font(.footnote.bold()).padding(.top, 6)
                }
            }
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 21).padding(.vertical, 26).frame(maxWidth: 250)
            .background(.regularMaterial, in: .rect(cornerRadius: 28))
            .shadow(color: .black.opacity(0.1), radius: 12, y: 3)
            .contentShape(.rect(cornerRadius: 28))
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("reader.notice")
        .accessibilityLabel(announcement)
        .accessibilityHint("Dismiss")
        .transition(.opacity)
        .task(id: notice.id) {
            UIAccessibility.post(notification: .announcement, argument: announcement)
            do { try await Task.sleep(for: .seconds(voiceOver ? 8 : 2.6)) } catch { return }
            clear()
        }
    }
}
