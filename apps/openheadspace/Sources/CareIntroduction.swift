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
        ZStack {
            Color.black.opacity(0.36).ignoresSafeArea()
            ViewThatFits(in: .vertical) {
                content
                ScrollView { content }
            }
            .frame(maxWidth: 395).background(Color.paper)
            .clipShape(.rect(cornerRadius: 20)).padding(.horizontal, 20).padding(.vertical, 14)
        }
        .presentationDetents([.large]).presentationBackground(.clear)
        .presentationDragIndicator(.hidden)
    }

    private var content: some View {
        VStack(spacing: 0) {
            ZStack(alignment: .topTrailing) {
                ZStack {
                    Color.action
                    Image(systemName: "cloud.fill").font(.system(size: 41)).foregroundStyle(.white)
                        .offset(x: 116, y: -43)
                    Image(systemName: "sparkles").font(.system(size: 26)).foregroundStyle(Color.sunshine)
                        .offset(x: -116, y: -56)
                    Artwork(.hill).frame(width: 157, height: 202)
                        .clipShape(.rect(cornerRadius: 20))
                        .overlay { RoundedRectangle(cornerRadius: 20).stroke(Color.midnight, lineWidth: 5) }
                        .offset(y: 28)
                    Label("River Park · Example", systemImage: "person.crop.circle")
                        .font(.display(12, weight: .medium)).foregroundStyle(Color.ink)
                        .padding(9).background(Color.white, in: .rect(cornerRadius: 8))
                        .offset(x: 63, y: 68)
                }.frame(height: 222).clipped().accessibilityHidden(true)
                SymbolButton("xmark", "Close introduction") { dismiss() }.padding(7)
                    .accessibilityIdentifier("intro-care-close")
            }
            VStack(spacing: 13) {
                Text("Explore the Care preview").font(.display(22))
                Text("Meet a fictional team, choose an example time and walk through setting up a visit.")
                    .font(.display(16, weight: .regular)).lineSpacing(4)
                Text("No medical care, coverage check or real booking is provided.")
                    .font(.display(14, weight: .medium)).foregroundStyle(.secondary)
                PrimaryButton(action, action: complete).accessibilityIdentifier("intro-care-action")
            }.multilineTextAlignment(.center).padding(21)
        }
    }
}
