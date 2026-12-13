import SwiftUI

struct CareTransition: View {
    @EnvironmentObject private var store: PracticeStore
    let blue: Bool
    let complete: () -> Void

    var body: some View {
        ZStack {
            if blue {
                LinearGradient(colors: [Color(hex: 0x2057e5), Color(hex: 0x549efb)], startPoint: .top, endPoint: .bottom)
                Image(systemName: "sparkle").font(.system(size: 30)).foregroundStyle(.yellow).offset(x: -110, y: -215)
                Image(systemName: "sparkle").font(.system(size: 16)).foregroundStyle(.yellow).offset(x: 117, y: 194)
                VStack {
                    Spacer()
                    Artwork(.cloud).frame(height: 123).opacity(0.83).mask(
                        LinearGradient(colors: [.clear, .white], startPoint: .top, endPoint: .bottom)
                    )
                }
            } else { Color.white }
            VStack(spacing: 24) {
                Text(blue ? "Preparing your next steps…" : "Setting up your care preview…")
                    .font(.display(blue ? 16 : 21)).foregroundStyle(blue ? .white : Color.ink)
                ProgressView().controlSize(.large).tint(blue ? .white : Color.zest)
            }.multilineTextAlignment(.center).padding(24)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier(blue ? "intake-preparing" : "care-preparing")
        .task {
            do { try await Task.sleep(for: .milliseconds(store.isTest ? 3600 : 550)) }
            catch { return }
            guard !Task.isCancelled else { return }
            complete()
        }
    }
}

struct CareIntroduction: View {
    @Environment(\.dismiss) private var dismiss
    let action: String
    let complete: () -> Void

    var body: some View {
        VStack(spacing: 15) {
            ZStack(alignment: .topTrailing) {
                Artwork(.cloud).frame(height: 196).clipShape(.rect(cornerRadius: 18))
                SymbolButton("xmark", "Close introduction") { dismiss() }.padding(12)
                    .accessibilityIdentifier("intro-care-close")
            }
            Text("Explore the Care preview").font(.display(22))
            Text("Take a look at a fictional team, choose a sample time and review what a visit setup might look like.")
                .font(.display(16, weight: .regular)).lineSpacing(4)
            Text("No medical care, coverage check or real booking is provided.").font(.display(14, weight: .medium)).foregroundStyle(.secondary)
            Spacer(minLength: 0)
            PrimaryButton(action, action: complete).accessibilityIdentifier("intro-care-action")
        }.multilineTextAlignment(.center).padding(23)
            .presentationDetents([.height(554), .large])
    }
}
