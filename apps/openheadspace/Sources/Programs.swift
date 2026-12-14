import SwiftUI
import PhotosUI

struct FeaturedCollection: View {
    @EnvironmentObject private var store: PracticeStore
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                BackButton(filled: false).padding(.leading, -10)
                Text("Collection").font(.display(14)).padding(.horizontal, 11).padding(.vertical, 5)
                    .background(.white.opacity(0.33), in: Capsule())
                Text("Your Mind Matters").font(.display(25)).padding(.top, -10)
                Text("Explore activities for reflecting, paying attention, and making space for your feelings.")
                    .font(.display(16, weight: .regular)).lineSpacing(4).padding(.top, -7)
                Button { store.open(.detail(Library.find("weather")!)) } label: {
                    Artwork(.cloud).aspectRatio(1.31, contentMode: .fit)
                        .clipShape(.rect(cornerRadius: 14))
                        .overlay(alignment: .topLeading) {
                            Text("Featured").font(.display(13)).foregroundStyle(Color.action)
                                .padding(8).background(.white, in: Capsule()).padding(10)
                        }
                }.buttonStyle(.plain).accessibilityLabel("Inner Weather")
                VStack(alignment: .leading, spacing: 6) {
                    Text("Inner Weather").font(.display(17))
                    Label("Meditation • 3–10 min", systemImage: "play.fill").font(.display(13, weight: .regular))
                }.foregroundStyle(Color.ink)
                VStack(alignment: .leading, spacing: 19) {
                    SectionHeading("A moment to reflect")
                    Carousel(items: Library.list(["weather", "kindness", "evening", "thoughts"]))
                    SectionHeading("Stories to listen to")
                    Carousel(items: Library.list(["reframe", "garden", "glass"]))
                    SectionHeading("Make time for a pause")
                    Carousel(items: Library.list(["break", "breath", "tea", "walk"]))
                }.foregroundStyle(Color.ink)
            }.padding(.horizontal, 24).padding(.bottom, 28).foregroundStyle(.white)
        }.background(alignment: .top) {
            LinearGradient(colors: [Color(hex: 0xff9c00), Color(hex: 0xff9c00), .white],
                           startPoint: .top, endPoint: .bottom).frame(height: 430).ignoresSafeArea(edges: .top)
        }
    }
}

struct ProgramOverview: View {
    @EnvironmentObject private var store: PracticeStore
    let path: Pathway
    @State private var expanded = Set<Int>()
    private var items: [(String, String)] {
        switch path.id {
        case "sleepplan": [
            ("Get ready for rest", "Look back on your day and give yourself a little space."),
            ("Try something new", "Notice which sounds and stories feel right for you."),
            ("Find your routine", "Return to the practices you enjoy most.")
        ]
        case "stress": [
            ("Make a little room", "Find the small pauses between tasks."),
            ("Notice what’s here", "Bring your attention to your surroundings."),
            ("Take the next step", "Choose what you would like to do next.")
        ]
        default: [
            ("Notice how you feel", "Put your experience into words."),
            ("Try a new perspective", "Come back to your senses."),
            ("Be kind to yourself", "Give your day a gentle ending.")
        ]
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(spacing: 12) {
                    Artwork(path.art).frame(height: 179)
                        .overlay(alignment: .bottom) {
                            Ellipse().fill(.white).frame(width: 580, height: 100).offset(y: 68).clipped()
                        }.clipped()
                    Text("Your plan for").font(.display(15, weight: .regular))
                    Text(path.title).font(.display(25)).multilineTextAlignment(.center).padding(.top, -8)
                    Label("\(path.sessions.count) sessions", systemImage: "calendar").font(.display(15, weight: .regular))
                    Text(path.subtitle).font(.display(16, weight: .regular)).lineSpacing(5)
                        .multilineTextAlignment(.center).padding(24)
                    ForEach(items.indices, id: \.self) { i in
                        Button {
                            withAnimation {
                                if expanded.contains(i) { expanded.remove(i) } else { expanded.insert(i) }
                            }
                        } label: {
                            VStack(alignment: .leading, spacing: 9) {
                                HStack {
                                    Text(items[i].0).font(.display(17))
                                    Spacer()
                                    Image(systemName: expanded.contains(i) ? "chevron.up" : "chevron.down")
                                }
                                Text(items[i].1).font(.display(15, weight: .regular)).lineSpacing(4)
                                if expanded.contains(i) {
                                    ForEach(Array(path.practices.dropFirst(2*i).prefix(2))) { item in
                                        Label(item.title, systemImage: item.kind.symbol).font(.display(14, weight: .medium))
                                    }
                                }
                            }
                            .padding(.horizontal, 18).padding(.vertical, 23).frame(maxWidth: .infinity, alignment: .leading)
                            .background(Color.milk, in: .rect(cornerRadius: 15))
                            .overlay(alignment: .topLeading) {
                                Text("Part \(i+1)").font(.display(12)).foregroundStyle(.white)
                                    .padding(.horizontal, 11).padding(.vertical, 5)
                                    .background(Color(hex: 0x3f2079), in: Capsule()).offset(x: 11, y: -11)
                            }
                        }.buttonStyle(.plain).multilineTextAlignment(.leading).padding(.horizontal,24).padding(.bottom, 13)
                    }
                }
            }.ignoresSafeArea(edges: .top)
            PrimaryButton(store.journal.activeCourse == path.id ? "Continue program" : "Begin program") {
                store.journal.activeCourse = path.id
                store.open(.program(path))
            }.padding(.horizontal, 24).padding(.vertical, 11).accessibilityIdentifier("program-begin")
        }
        .overlay(alignment: .topLeading) {
            SymbolButton("xmark", "Close") { store.back() }.padding(.leading, 14).padding(.top, 5).accessibilityIdentifier("program-close")
        }
    }
}

struct ProgramSessions: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    @EnvironmentObject private var store: PracticeStore
    let path: Pathway
    @State private var options = false
    @State private var leaving = false
    @State private var requestedLeave = false
    @State private var requestedOverview = false
    @State private var confirmedLeave = false
    @State private var introduction = false
    @State private var beginAfterPreview = false
    private var next: Practice { store.journal.next(path) }
    private var done: Set<String> { store.journal.completed(path) }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                SymbolButton("chevron.left", "Back", dark: true, filled: false) { store.back() }.accessibilityIdentifier("back")
                Spacer(minLength: 8)
                VStack(spacing: 4) {
                    Text("GUIDED PROGRAM").font(.display(11)).tracking(1.7)
                    Text(path.title).font(.display(18))
                }.foregroundStyle(.white)
                Spacer(minLength: 8)
                SymbolButton("ellipsis", "Program options", dark: true, filled: false) { options = true }
                    .accessibilityIdentifier("program-options")
            }
            .padding(.horizontal, 10).padding(.bottom, 19).padding(.top, 6)
            .background(LinearGradient(colors: [Color(hex: 0x003dcf), .blue], startPoint: .top, endPoint: .bottom).ignoresSafeArea(edges: .top))
            ScrollView {
                VStack(spacing: 16) {
                    let index = (path.sessions.firstIndex(of: next.id) ?? 0) + 1
                    Text(done.count == path.sessions.count ? "PROGRAM COMPLETE" : "PART \((index + 1)/2)  •  SESSION \(index)")
                        .font(.display(12, weight: .medium)).tracking(1.35).foregroundStyle(.secondary)
                    Text(done.count == path.sessions.count ? "Keep practicing" : "Easing in").font(.display(23))
                    if path.id == "sleepplan" {
                        GuideWelcomeCard(compact: done.contains("unwind")) {
                            store.player.pause()
                            introduction = true
                        }
                    }
                    ForEach(path.practices) { item in
                        Button { store.begin(item, course: path) } label: {
                            if item.id == next.id {
                                VStack(alignment: .leading, spacing: 0) {
                                    Artwork(item.art).aspectRatio(1.5, contentMode: .fit)
                                        .overlay(alignment: .bottomTrailing) {
                                            Image(systemName: "play.fill").foregroundStyle(.white)
                                                .frame(width: 55, height: 55).background(Color.action, in: Circle())
                                                .offset(x: -18, y: 25)
                                        }
                                    VStack(alignment: .leading, spacing: 7) {
                                        Text(item.title).font(.display(19))
                                        Label(item.detail, systemImage: item.kind.symbol).font(.display(14, weight: .regular))
                                        Text(item.about).font(.display(15, weight: .regular)).lineSpacing(3)
                                    }.padding(20)
                                }.background(Color.milk).clipShape(.rect(cornerRadius: 18))
                            } else {
                                HStack(spacing: 14) {
                                    Artwork(item.art).frame(width: 86, height: 70).clipShape(.rect(cornerRadius: 11))
                                    VStack(alignment: .leading, spacing: 5) {
                                        Text(item.title).font(.display(16))
                                        Text(item.length).font(.display(14, weight: .regular))
                                    }
                                    Spacer()
                                    Image(systemName: done.contains(item.id) ? "checkmark.circle.fill" : "play.circle")
                                        .foregroundStyle(done.contains(item.id) ? .green : Color.action)
                                }.padding(13).background(Color.milk, in: .rect(cornerRadius: 14))
                            }
                        }.buttonStyle(.plain).multilineTextAlignment(.leading).accessibilityIdentifier("program-play-" + item.id)
                    }
                }.padding(24)
            }
        }
        .fullScreenCover(isPresented: $introduction, onDismiss: {
            if beginAfterPreview {
                beginAfterPreview = false
                store.begin(next, course: path)
            }
        }) {
            EveningIntroduction {
                beginAfterPreview = true
                introduction = false
            }
        }
        .sheet(isPresented: $options, onDismiss: {
            if requestedLeave { requestedLeave = false; leaving = true }
            if requestedOverview {
                requestedOverview = false
                if store.path.dropLast().last == .pathway(path) { store.back() }
                else { store.open(.pathway(path)) }
            }
        }) {
            VStack(alignment: .leading, spacing: 3) {
                Button { requestedOverview = true; options = false } label: {
                    Label("View program overview", systemImage: "info.circle")
                        .frame(maxWidth: .infinity, minHeight: 48, alignment: .leading)
                        .contentShape(Rectangle())
                }
                .accessibilityIdentifier("program-overview")
                Button { requestedLeave = true; options = false } label: {
                    Label("Leave program", systemImage: "rectangle.portrait.and.arrow.right")
                        .frame(maxWidth: .infinity, minHeight: 48, alignment: .leading)
                        .contentShape(Rectangle())
                }
                .foregroundStyle(.red).accessibilityIdentifier("program-leave")
            }
            .buttonStyle(.plain)
            .font(.body.weight(.medium))
            .foregroundStyle(Color.ink)
            .padding(.horizontal, 24).padding(.top, 12)
            .presentationDetents(typeSize.isAccessibilitySize ? [.medium, .large] : [.height(156), .medium])
            .presentationBackground(.white)
            .presentationCornerRadius(22)
            .presentationDragIndicator(.visible)
        }
        .fullScreenCover(isPresented: $leaving, onDismiss: {
            guard confirmedLeave else { return }
            confirmedLeave = false
            if store.journal.activeCourse == path.id { store.journal.activeCourse = nil }
            store.choose(.explore)
        }) {
            PracticeDecision(title: "Do you want to leave this program?",
                             detail: "You can come back at any time. Your progress will be here when you return.",
                             primary: "Leave program", secondary: "Stay", stacked: true) {
                confirmedLeave = true
            }
        }
    }
}

struct PodcastLibrary: View {
    @EnvironmentObject private var store: PracticeStore
    var body: some View {
        Page("Podcasts") {
            Button { store.open(.episodes) } label: {
                VStack(alignment: .leading, spacing: 10) {
                    PodcastCover().aspectRatio(1.5, contentMode: .fit).clipShape(.rect(cornerRadius: 14))
                    Text("Open Radio").font(.display(19))
                    Label("Podcast • 2 episodes", systemImage: "waveform").font(.display(14, weight: .regular))
                }
            }.buttonStyle(.plain).accessibilityIdentifier("podcast-open")
        }
    }
}

struct PodcastCover: View {
    var body: some View {
        ZStack {
            Color(hex: 0xffd100)
            Text("Open\nRadio").font(.display(28)).foregroundStyle(Color.zest)
                .padding(21).background(.white, in: .rect(cornerRadius: 27)).offset(x: -27)
            EbbFace().frame(width: 84, height: 84).offset(x: 54, y: -39)
        }
    }
}

struct EpisodeList: View {
    @EnvironmentObject private var store: PracticeStore
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 17) {
                PodcastCover().frame(height: 230).clipShape(.rect(cornerRadius: 17)).padding(.horizontal, -16)
                Text("Open Radio").font(.display(31))
                Label("Podcast", systemImage: "waveform").font(.display(14, weight: .regular))
                Text("Short stories about the quieter parts of everyday life.").lineSpacing(4)
                SectionHeading("Episodes")
                ForEach(Library.entries.filter { $0.kind == .podcast }) { item in
                    Button { store.open(.detail(item)) } label: {
                        VStack(alignment: .leading, spacing: 9) {
                            HStack {
                                Text(item.title).font(.display(16))
                                Spacer()
                                Image(systemName: "chevron.right").font(.system(size: 14, weight: .semibold))
                            }
                            Text(item.about).font(.display(14, weight: .regular)).lineSpacing(3)
                            Label(item.length, systemImage: "play.circle.fill").foregroundStyle(Color.action)
                        }.padding(18).background(Color.milk, in: .rect(cornerRadius: 16))
                    }.buttonStyle(.plain).multilineTextAlignment(.leading).accessibilityIdentifier("episode-" + item.id)
                }
            }.padding(.horizontal, 24).padding(.bottom, 150)
        }
        .overlay(alignment: .topLeading) { BackButton().padding(17) }
    }
}

/// An offline FAQ. A user-selected image is held only as a small, in-memory
/// preview. There is no network transport, attachment persistence or recipient.
struct SupportView: View {
    @EnvironmentObject private var store: PracticeStore
    private enum Preview { case example, photo(UIImage) }
    private struct Message: Identifiable {
        let id = UUID()
        let text: String
        let sent: Bool
        var preview: Preview? = nil
    }

    @State private var text = ""
    @State private var messages: [Message] = []
    @State private var waiting = false
    @State private var draft: Preview?
    @State private var photo: PhotosPickerItem?
    @State private var choosePhoto = false
    @State private var failed = false
    @State private var loading = false
    @FocusState private var composing: Bool
    private var disabled: Bool {
        waiting || loading || (text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && draft == nil)
    }

    var body: some View {
        VStack(spacing: 0) {
            TopBar(title: "Member Support")
            Text("Offline help").font(.display(16)).foregroundStyle(.white).frame(maxWidth: .infinity, minHeight: 48)
                .background(Color(hex: 0x00ba7c))
            ScrollViewReader { reader in
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        bubble(Message(text: "Hi! This is an offline FAQ. Ask about a saved session, reminders, playback, or your profile. Text and image previews stay on this screen.", sent: false))
                        ForEach(messages) { item in bubble(item).id(item.id) }
                        if waiting {
                            HStack(spacing: 6) {
                                ForEach(0..<3) { _ in Circle().fill(.secondary).frame(width: 7, height: 7) }
                            }.padding(16).background(Color.milk, in: .rect(cornerRadius: 11))
                                .accessibilityElement(children: .ignore).accessibilityLabel("Finding an offline answer")
                                .accessibilityIdentifier("support-progress").id("support-progress")
                        }
                    }.padding(20)
                }.onChange(of: messages.count) { _, _ in
                    if waiting { reader.scrollTo("support-progress", anchor: .bottom) }
                    else if let last = messages.last { reader.scrollTo(last.id, anchor: .bottom) }
                }.scrollDismissesKeyboard(.interactively)
            }
            if let draft {
                HStack(spacing: 14) {
                    attachment(draft).frame(width: 65, height: 58).clipShape(.rect(cornerRadius: 7))
                    Text("Private preview only. Nothing will be uploaded.").font(.display(13, weight: .regular))
                        .frame(maxWidth: .infinity, alignment: .leading)
                    SymbolButton("xmark", "Remove preview", filled: false) { self.draft = nil }
                }.padding(.horizontal, 16).padding(.vertical, 9).background(Color.milk)
                    .accessibilityIdentifier("support-preview")
            }
            HStack(spacing: 9) {
                TextField("Type a message…", text: $text, axis: .vertical).lineLimit(1...5)
                    .focused($composing).accessibilityIdentifier("support-text")
                Button { send() } label: { Image(systemName: "paperplane").frame(width: 40, height: 44) }
                    .disabled(disabled).accessibilityLabel("Show locally").accessibilityIdentifier("support-send")
                if loading { ProgressView() }
                else {
                    Menu {
                        Button("Preview a photo", systemImage: "photo") { composing = false; choosePhoto = true }
                        Button("Try a sample illustration", systemImage: "sparkles") {
                            composing = false
                            draft = .example
                        }.accessibilityIdentifier("support-example")
                    } label: { Image(systemName: "paperclip").frame(width: 39, height: 44) }
                        .accessibilityLabel("Add local attachment").accessibilityIdentifier("support-attach")
                }
            }.padding(.horizontal, 15).padding(.vertical, 7).background(Color.milk)
        }
        .photosPicker(isPresented: $choosePhoto, selection: $photo, matching: .images)
        .task(id: photo) {
            guard let photo else { return }
            loading = true
            defer { loading = false; self.photo = nil }
            guard let data = try? await photo.loadTransferable(type: Data.self), !Task.isCancelled,
                  let thumb = UIImage(data: data)?.preparingThumbnail(of: CGSize(width: 720, height: 720)) else {
                if !Task.isCancelled { failed = true }
                return
            }
            draft = .photo(thumb)
        }
        .alert("Photo unavailable", isPresented: $failed) {
            Button("OK") {}
        } message: { Text("Please select a different image or try the sample illustration.") }
    }

    @ViewBuilder private func attachment(_ preview: Preview) -> some View {
        switch preview {
        case .example: Artwork(.radiance)
        case .photo(let image): Image(uiImage: image).resizable().scaledToFill()
        }
    }

    private func bubble(_ item: Message) -> some View {
        VStack(alignment: item.sent ? .trailing : .leading, spacing: 9) {
            Text(item.text).font(.display(15, weight: .regular)).lineSpacing(4)
                .foregroundStyle(item.sent ? .white : Color.ink).padding(13)
                .background(item.sent ? Color(hex: 0x008456) : .milk, in: .rect(cornerRadius: 9))
                .accessibilityIdentifier(item.sent ? "support-question" : item.text.hasPrefix("Hi!") ? "support-greeting" : "support-reply")
            if let preview = item.preview {
                attachment(preview).frame(width: 218, height: 147).clipShape(.rect(cornerRadius: 10))
                    .accessibilityElement(children: .ignore).accessibilityLabel("Private attachment preview")
                    .accessibilityIdentifier("support-image")
            }
        }
        .frame(maxWidth: .infinity, alignment: item.sent ? .trailing : .leading)
        .padding(item.sent ? .leading : .trailing, 43)
    }

    private func send() {
        guard !disabled else { return }
        let cleaned = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let query = cleaned.lowercased()
        messages.append(Message(text: cleaned.isEmpty ? "Image preview" : cleaned, sent: true, preview: draft))
        text = ""
        composing = false
        draft = nil
        waiting = true
        let answer: String
        if query.isEmpty { answer = "This image stays in the preview. Nothing is uploaded or analyzed. You can type a question about the app." }
        else if query.contains("remind") || query.contains("notif") { answer = "Choose Profile → Settings → Notifications. Select a daily or bedtime reminder and allow alerts when prompted." }
        else if query.contains("download") || query.contains("save") { answer = "All sessions work offline. Open a session, then choose Download. You’ll find it under Settings → Downloads." }
        else if query.contains("profile") || query.contains("account") { answer = "Open Profile → Settings → Account & Subscription to edit your name, change the illustration, or delete your local profile." }
        else if query.contains("sound") || query.contains("play") { answer = "Check guidance and volume in the player’s sound controls. If you see a gear, open it first to find Sound." }
        else { answer = "I can help with saved sessions, reminders, playback, or your profile. Try typing one of those topics." }
        Task {
            try? await Task.sleep(for: .milliseconds(store.isTest ? 3800 : 680))
            messages.append(Message(text: answer, sent: false))
            waiting = false
        }
    }
}
