import SwiftUI
import AVKit

enum GuideChoice: String, CaseIterable, Identifiable {
    case lily = "Lily"
    case norman = "Norman"
    case quiet = "Sounds only"
    var id: String { rawValue }

    init(guided: Bool, alternate: Bool) {
        self = guided ? (alternate ? .norman : .lily) : .quiet
    }

    var art: SceneArt {
        switch self {
        case .lily: .blossom
        case .norman: .forest
        case .quiet: .starlight
        }
    }

    var description: String {
        switch self {
        case .lily: "A clear, warm voice. Lily reads each prompt in English with small pauses for reflection."
        case .norman: "A lower, steady voice. Norman reads the same prompts in English, at a different pace."
        case .quiet: "Keep the background track and take the session at your own pace, without any spoken guidance."
        }
    }
}

struct GuideChoices: View {
    @Binding var selection: GuideChoice
    var dark = false
    var body: some View {
        VStack(spacing: 8) {
            ForEach(GuideChoice.allCases) { guide in
                ChoiceRow(title: guide.rawValue, selected: selection == guide, dark: dark, art: guide.art) {
                    selection = guide
                }.accessibilityIdentifier("guide-" + guide.rawValue)
            }
        }
    }
}

struct PlayerGuidePicker: View {
    @EnvironmentObject private var store: PracticeStore
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var player: PracticePlayer
    @State private var choice: GuideChoice = .lily
    var body: some View {
        VStack(spacing: 9) {
            ScrollView {
                VStack(spacing: 12) {
                    Text("Choose your guide").font(.display(21)).padding(.bottom, 12)
                    ForEach(GuideChoice.allCases) { guide in
                        let selected = guide == choice
                        Button { withAnimation(.easeInOut(duration: 0.18)) { choice = guide } } label: {
                            VStack(alignment: .leading, spacing: 12) {
                                HStack(alignment: .top, spacing: 12) {
                                    Artwork(guide.art).frame(width: 59, height: 59).clipShape(Circle())
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(guide.rawValue).font(.display(17))
                                        Text(guide == .quiet ? "Ambient sound" : "Synthesized English voice")
                                            .font(.display(14, weight: .regular))
                                    }.frame(maxWidth: .infinity, alignment: .leading).padding(.top, 7)
                                    if selected { ChoiceMark(selected: true) }
                                }
                                if selected {
                                    Text(guide.description).lineSpacing(4).font(.display(16, weight: .regular))
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                            }
                            .multilineTextAlignment(.leading)
                            .padding(19).background(Color.milk, in: .rect(cornerRadius: 17))
                            .overlay { if selected { RoundedRectangle(cornerRadius: 17).strokeBorder(Color.ink.opacity(0.7), lineWidth: 3) } }
                        }.buttonStyle(.plain).accessibilityAddTraits(selected ? .isSelected : [])
                            .accessibilityIdentifier("voice-" + guide.rawValue)
                    }
                }.padding(24).padding(.top, 12)
            }
            PrimaryButton("Select guide") {
                if choice == .quiet { player.setGuide(false) }
                else { player.setNarrator(alternate: choice == .norman) }
                store.journal.guided = choice != .quiet
                store.journal.alternate = player.alternate
                dismiss()
            }.padding(.horizontal, 24).padding(.bottom, 11)
                .accessibilityIdentifier("voice-apply")
        }
        .foregroundStyle(Color.ink).presentationBackground(.white)
        .presentationDragIndicator(.visible).presentationDetents([.height(590), .large])
        .onAppear { choice = GuideChoice(guided: player.guided, alternate: player.alternate) }
    }
}

struct PlayerInfo: View {
    @EnvironmentObject private var store: PracticeStore
    @Environment(\.dismiss) private var dismiss
    let item: Practice

    var body: some View {
        VStack(spacing: 16) {
            HStack(spacing: 15) {
                Group {
                    if item.id == "perspective" { SkyArt(.perspective) }
                    else { Artwork(item.art) }
                }.frame(width: 83, height: 57).clipShape(.rect(cornerRadius: 8))
                VStack(alignment: .leading, spacing: 6) {
                    Text(item.title).font(.display(16))
                    Label(item.detail, systemImage: item.kind.symbol).font(.display(13, weight: .regular))
                }
                Spacer()
            }
            Spacer(minLength: 4)
            PrimaryButton("See full detail page", color: .ink) {
                dismiss()
                store.showingPlayer = false
                if store.path.last != .detail(item) { store.open(.detail(item)) }
            }.accessibilityIdentifier("player-details")
        }
        .padding(24).padding(.top, 14)
        .presentationBackground(.white).presentationDragIndicator(.visible)
        .presentationDetents([.height(220), .large]).foregroundStyle(Color.ink)
    }
}

struct PlayerSettings: View {
    @EnvironmentObject private var store: PracticeStore
    @ObservedObject var player: PracticePlayer
    @State private var sound = false
    @State private var transcript = false
    @State private var timer = false
    let item: Practice
    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                if item.kind.spoken {
                    Toggle("Closed Captions", isOn: $store.journal.captions)
                        .padding(.horizontal, 18).padding(.vertical, 16)
                        .background(Color.milk, in: .rect(cornerRadius: 17))
                        .accessibilityIdentifier("player-captions")
                    Toggle(isOn: $store.journal.useHaptics) {
                        VStack(alignment: .leading, spacing: 5) {
                            Text("Haptic Assistance")
                            Text("A light tap marks the start of each caption on supported devices.")
                                .font(.display(13, weight: .regular)).fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .disabled(!store.journal.captions)
                    .padding(18).background(Color.milk, in: .rect(cornerRadius: 17))
                    .accessibilityIdentifier("player-haptics")
                }
                VStack(spacing: 0) {
                    LinkRow("slider.horizontal.3", "Sound") { sound = true }.accessibilityIdentifier("player-sound")
                    if item.kind.spoken {
                        Divider()
                        LinkRow("text.alignleft", "Transcript") { transcript = true }.accessibilityIdentifier("player-transcript")
                    }
                    Divider()
                    LinkRow("timer", "Timer") { timer = true }.accessibilityIdentifier("player-timer")
                }
            }.font(.display(16, weight: .medium)).padding(24).padding(.top, 12)
        }
        .foregroundStyle(Color.ink)
        .presentationDragIndicator(.visible).presentationBackground(.white)
        .presentationDetents([.height(250), .large]).tint(.action)
        .sheet(isPresented: $transcript) { TranscriptView(practice: item) }
        .sheet(isPresented: $sound) { AudioOptions(player: player, dark: false) }
        .sheet(isPresented: $timer) { TimerPicker(player: player, dark: false) }
    }
}

struct AudioRouteButton: UIViewRepresentable {
    var dark = false
    func makeUIView(context: Context) -> AVRoutePickerView {
        let button = AVRoutePickerView()
        button.tintColor = dark ? .white : UIColor(Color.ink)
        button.activeTintColor = UIColor(Color.action)
        button.prioritizesVideoDevices = false
        button.accessibilityLabel = "AirPlay"
        return button
    }
    func updateUIView(_ uiView: AVRoutePickerView, context: Context) {
        uiView.tintColor = dark ? .white : UIColor(Color.ink)
    }
}
