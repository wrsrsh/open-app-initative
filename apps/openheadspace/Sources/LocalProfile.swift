import SwiftUI

struct ProfileSetup: View {
    @Environment(\.dismiss) private var dismiss
    @Binding var agreed: Bool
    let finish: (String, String, String, Bool) -> Void
    @State private var page = 0
    @State private var label = ""
    @State private var given = ""
    @State private var family = ""
    @FocusState private var active: Field?
    private enum Field { case label, given, family }
    private var title: String { label.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var validLabel: Bool { (1...32).contains(title.count) && !title.contains("@") }
    private var validNames: Bool {
        [given, family].allSatisfy { $0.count <= 28 && !$0.contains("@") && ($0.isEmpty || !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty) }
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                SymbolButton(page == 0 ? "xmark" : "chevron.left", page == 0 ? "Close" : "Back", filled: false) {
                    active = nil
                    if page == 0 { dismiss() } else { page -= 1 }
                }.accessibilityIdentifier("setup-back")
                Spacer()
            }.overlay { Text("OpenHeadspace").font(.display(16)) }.padding(.horizontal, 9)
            Divider()
            ScrollView {
                VStack(spacing: 14) {
                    HStack { Wordmark().scaleEffect(0.75, anchor: .leading); Spacer() }
                    switch page {
                    case 0: choices
                    case 1: naming
                    default: details
                    }
                }.padding(.horizontal, 30).padding(.vertical, 22)
            }.scrollDismissesKeyboard(.interactively)
        }.padding(.top, 8)
    }

    private var choices: some View {
        VStack(spacing: 14) {
            Text("Your practice, your way").font(.display(23)).multilineTextAlignment(.center)
            Text("Save your sessions and reflections on this device. No email or password needed.")
                .font(.display(15, weight: .regular)).multilineTextAlignment(.center).lineSpacing(4)
            PrimaryButton("Create your profile") { page = 1 }.accessibilityIdentifier("setup-create")
            OutlineButton("Try the sample profile") {
                agreed = true
                finish("Sample practice", "Alex", "Smith", true)
            }.accessibilityIdentifier("profile-demo")
            Divider().padding(.vertical, 15)
            benefits
        }.padding(.top, 48)
    }

    private var naming: some View {
        VStack(spacing: 15) {
            Text("Name your profile").font(.display(24))
            Text("Choose a label to recognize your practice on this device.").font(.display(15, weight: .regular))
                .multilineTextAlignment(.center).lineSpacing(4)
            entry("Profile label", $label, .label, "setup-label")
                .submitLabel(.next).onSubmit { if validLabel { active = nil; page = 2 } }
            if !label.isEmpty && !validLabel {
                Text("Use up to 32 characters and leave out email addresses.").font(.display(13)).foregroundStyle(.red)
            }
            PrimaryButton("Continue") { active = nil; page = 2 }.disabled(!validLabel)
                .accessibilityIdentifier("setup-continue")
            benefits.padding(.top, 28)
        }.padding(.top, 50)
    }

    private var details: some View {
        VStack(spacing: 13) {
            Text("Create your profile").font(.display(24))
            HStack {
                Text(title).font(.display(15, weight: .regular)).lineLimit(1)
                Spacer()
                Button("Edit label") { active = nil; page = 1 }.font(.display(14))
            }.padding(.horizontal, 3).frame(minHeight: 42)
            entry("First name (optional)", $given, .given, "onboard-name").submitLabel(.next).onSubmit { active = .family }
            entry("Last name (optional)", $family, .family, "onboard-family").submitLabel(.done).onSubmit { active = nil }
            Button {
                active = nil
                agreed.toggle()
            } label: {
                Label("Save my profile and activity on this device", systemImage: agreed ? "checkmark.square.fill" : "square")
                    .font(.display(15, weight: .regular)).multilineTextAlignment(.leading)
            }.buttonStyle(.plain).frame(minHeight: 44).accessibilityIdentifier("setup-storage")
            VStack(alignment: .leading, spacing: 8) {
                requirement("Your profile has a label", validLabel)
                requirement("Names are optional, up to 28 characters each", validNames)
                requirement("Local storage confirmed", agreed)
            }.frame(maxWidth: .infinity, alignment: .leading)
            PrimaryButton("Create profile") { active = nil; finish(title, given, family, false) }
                .disabled(!agreed || !validNames || !validLabel).accessibilityIdentifier("profile-continue")
        }.padding(.top, 28)
    }

    private func requirement(_ text: String, _ met: Bool) -> some View {
        Label(text, systemImage: met ? "checkmark" : "circle")
            .font(.display(13, weight: .regular)).foregroundStyle(met ? Color(hex: 0x02754d) : .secondary)
    }

    private func entry(_ prompt: String, _ binding: Binding<String>, _ field: Field, _ id: String) -> some View {
        TextField(prompt, text: binding).focused($active, equals: field).accessibilityIdentifier(id)
            .autocorrectionDisabled().textInputAutocapitalization(.words)
            .padding(16).overlay { RoundedRectangle(cornerRadius: 11).stroke(.black.opacity(0.25)) }
    }

    private var benefits: some View {
        VStack(spacing: 20) {
            Text("Support for life’s moments").font(.display(16))
            HStack(spacing: 8) {
                ForEach([SceneArt.sunrise, .dream, .blossom], id: \.self) { illustration in
                    VStack {
                        Artwork(illustration).frame(width: 79, height: 79).clipShape(Circle())
                        Text(illustration == .sunrise ? "Begin" : illustration == .dream ? "Rest" : "Reflect")
                            .font(.display(13, weight: .regular))
                    }.frame(maxWidth: .infinity)
                }
            }
        }
    }
}

struct TodayPreview: View {
    @EnvironmentObject private var store: PracticeStore
    var body: some View {
        TodayView(preview: true).disabled(true)
            .safeAreaInset(edge: .bottom, spacing: 0) {
                VStack(spacing: 7) {
                    Text("Preview · All practices are free").font(.display(14, weight: .regular))
                    PrimaryButton("Start practicing") { store.journal.guestPreview = false }
                        .accessibilityIdentifier("preview-open")
                }.padding(.horizontal, 24).padding(.vertical, 10).background(.ultraThinMaterial)
            }
    }
}

struct LockedProfile: View {
    @EnvironmentObject private var store: PracticeStore
    var body: some View {
        VStack(spacing: 24) {
            Spacer()
            Artwork(.evening).frame(width: 190, height: 190).clipShape(Circle())
            Text("Profile locked").font(.display(27))
            Text("Unlock this device’s profile to return to your practice.")
                .font(.display(16, weight: .regular)).multilineTextAlignment(.center)
            Spacer()
            PrimaryButton("Unlock", symbol: "lock.open.fill") { Task { await store.reopen() } }
                .disabled(store.verifying).accessibilityIdentifier("unlock-profile")
        }.padding(24)
    }
}

struct ReturnToProfile: View {
    @EnvironmentObject private var store: PracticeStore
    @State private var confirmation = false
    @State private var acknowledged = false
    @State private var picker = false
    @State private var chosen = false
    private var protected: Bool { store.journal.profileLock == true }

    var body: some View {
        if picker { selectProfile } else { welcome }
    }

    private var welcome: some View {
        VStack(spacing: 12) {
            SkyArt(.welcome).frame(height: 290).ignoresSafeArea(edges: .top)
            Text("Welcome to OpenHeadspace").font(.display(26)).tracking(-0.9).multilineTextAlignment(.center)
            Text("Make time for your mind.").font(.display(16, weight: .regular))
            Spacer()
            VStack(spacing: 12) {
                Button { acknowledged.toggle() } label: {
                    Label("Use my profile and activity stored on this device", systemImage: acknowledged ? "checkmark.square.fill" : "square")
                        .font(.display(14, weight: .regular)).multilineTextAlignment(.leading)
                }.buttonStyle(.plain).frame(minHeight: 44).accessibilityIdentifier("reopen-consent")
                PrimaryButton("Open my profile") { chosen = false; picker = true }
                    .disabled(!acknowledged).accessibilityIdentifier("reopen-profile")
                if !protected {
                    OutlineButton("Clear data and start over") { confirmation = true }
                        .confirmationDialog("Delete your local profile?", isPresented: $confirmation, titleVisibility: .visible) {
                            Button("Delete profile", role: .destructive) { store.resetProfile() }
                        } message: { Text("Your history, saved items and reflections will be permanently removed.") }
                }
            }.padding(.horizontal, 24).padding(.bottom, 14)
        }
    }

    private var selectProfile: some View {
        VStack(spacing: 16) {
            HStack {
                Button { picker = false } label: { Label("Back", systemImage: "chevron.left") }
                Spacer()
            }.overlay { Text("Open profile").font(.display(18)) }.padding(.vertical, 17)
            Button { chosen.toggle() } label: {
                HStack(spacing: 13) {
                    Image(systemName: protected ? "lock.fill" : "person.fill").frame(width: 33)
                    VStack(alignment: .leading, spacing: 5) {
                        Text(protected ? "Locked profile" : store.journal.localLabel ?? "My practice").font(.display(16))
                        Text("On this iPhone").font(.display(14, weight: .regular)).foregroundStyle(.secondary)
                    }
                    Spacer()
                    Image(systemName: chosen ? "checkmark.circle.fill" : "circle").foregroundStyle(Color.action)
                }.padding(16).background(Color.milk, in: .rect(cornerRadius: 13))
            }.buttonStyle(.plain).accessibilityIdentifier("local-profile-choice")
            Text(protected ? "Use your device’s authentication to open this profile." : "You can enable Profile Lock in Account & Subscription.")
                .font(.display(15, weight: .regular)).foregroundStyle(.secondary).lineSpacing(4).frame(maxWidth: .infinity, alignment: .leading)
            PrimaryButton(protected ? "Unlock profile" : "Continue") { Task { await store.reopen() } }
                .disabled(!chosen || store.verifying).accessibilityIdentifier("confirm-reopen")
            Spacer()
        }.padding(.horizontal, 24)
    }
}
