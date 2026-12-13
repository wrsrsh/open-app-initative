import SwiftUI

struct HeroBanner: View {
    @EnvironmentObject private var store: PracticeStore
    let art: SceneArt
    let id: String
    let summary: String
    var dark = false
    private var saved: Bool { store.journal.favorites.contains(id) }

    var body: some View {
        Group {
            if id == "perspective" { SkyArt(.perspective) }
            else if id == "basics" { SkyArt(.course) }
            else { Artwork(art) }
        }
            .aspectRatio(1.50, contentMode: .fit)
            .clipShape(.rect(cornerRadius: 10))
            .overlay(alignment: .top) {
                HStack(spacing: 4) {
                    BackButton(dark: dark)
                    Spacer()
                    SymbolButton(saved ? "heart.fill" : "heart", saved ? "Remove from Favorites" : "Add to Favorites", dark: dark) {
                        store.journal.toggleFavorite(id)
                    }
                    .accessibilityIdentifier("detail-favorite")
                    .accessibilityAddTraits(saved ? .isSelected : [])
                    ShareLink(item: summary) {
                        Image(systemName: "square.and.arrow.up").font(.system(size: 18, weight: .semibold))
                            .foregroundStyle(dark ? Color.white : .ink)
                            .frame(width: 41, height: 41)
                            .background((dark ? Color.midnight : .white).opacity(0.94), in: Circle())
                            .frame(width: 45, height: 45).contentShape(Rectangle())
                    }.accessibilityLabel("Share").buttonStyle(.plain)
                }.padding(7)
            }
    }
}

struct DetailView: View {
    @EnvironmentObject private var store: PracticeStore
    let practice: Practice
    @State private var length = 0
    @State private var guide = GuideChoice.lily
    @State private var presentLength = false
    @State private var showTranscript = false
    @State private var showAbout = false

    private var dark: Bool { practice.dark }
    private var pinned: Bool { store.journal.pinned.contains(practice.id) }
    private var resume: ResumePoint? {
        guard let point = store.journal.resumePoint, point.practiceID == practice.id,
              point.duration == length * 60, point.position > 1 else { return nil }
        return point
    }
    private var foreground: Color { dark ? .white : .ink }
    private var background: Color { dark ? .midnight : .white }

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    HeroBanner(art: practice.art, id: practice.id, summary: "\(practice.title) • \(practice.detail)\n\(practice.about)\nOpenHeadspace", dark: dark)
                        .padding(.horizontal, 8).padding(.top, 5)
                    VStack(alignment: .leading, spacing: 0) {
                        Text(practice.title).font(.display(32)).tracking(-0.9)
                            .fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
                        HStack(spacing: 6) {
                            Image(systemName: practice.kind.symbol).font(.system(size: 13))
                            Text(practice.detail).font(.display(15, weight: .regular))
                        }.padding(.top, 12)
                        if practice.id != "perspective" {
                            Text(practice.about).font(.display(17, weight: .regular)).lineSpacing(5)
                                .fixedSize(horizontal: false, vertical: true).padding(.top, 15)
                        }
                        if practice.kind.spoken {
                            SectionHeading("Choose your guide").padding(.top, practice.id == "perspective" ? 64 : 28)
                            GuideChoices(selection: $guide, dark: dark).padding(.top, 13)
                            OutlineButton("About our guides") { showAbout = true }.padding(.top, 26)
                        }
                        PinButton(id: practice.id, files: Set(practice.files), count: 1, dark: dark).padding(.top, 22)
                        Button { presentLength = true } label: {
                            HStack {
                                Label("Length", systemImage: "clock").font(.display(16))
                                Spacer()
                                Text("\(length) min").font(.display(16, weight: .medium))
                                Image(systemName: "chevron.down").font(.system(size: 13, weight: .bold))
                            }.padding(19).contentShape(Rectangle())
                                .background(dark ? Color.indigoCard : .milk, in: .rect(cornerRadius: 10))
                        }.buttonStyle(.plain).padding(.top, 24).accessibilityIdentifier("detail-length")
                        if practice.kind.spoken {
                            LinkRow("text.alignleft", "Read transcript") { showTranscript = true }.padding(.top, 10)
                        }
                        if practice.id == "perspective", let basics = Library.courses.first(where: { $0.id == "basics" }) {
                            Divider().padding(.vertical, 22)
                            SectionHeading("Continue learning")
                            CourseRow(course: basics).padding(.top, 17)
                        }
                    }.padding(.horizontal, 24).padding(.top, 24).padding(.bottom, 29)
                }
            }
            VStack(spacing: 4) {
                if resume != nil {
                    Button("Start over") { start(resume: false) }
                        .font(.display(15)).buttonStyle(.plain).frame(minHeight: 40)
                }
                PrimaryButton(resume == nil ? "Play" : "Resume", symbol: "play.fill") {
                    start(resume: resume != nil)
                }
                .accessibilityIdentifier("detail-play")
            }.padding(.horizontal, 24).padding(.vertical, 12).background(background)
        }
        .foregroundStyle(foreground)
        .background(background.ignoresSafeArea())
        .environment(\.colorScheme, dark ? .dark : .light)
        .onAppear {
            guard length == 0 else { return }
            length = store.journal.length(for: practice)
            guide = GuideChoice(guided: resume?.guided ?? store.journal.guided, alternate: resume?.alternate ?? store.journal.alternate)
        }
        .sheet(isPresented: $presentLength) { LengthPicker(values: practice.minutes, selected: $length, dark: dark) }
        .sheet(isPresented: $showTranscript) { TranscriptView(practice: practice, dark: dark) }
        .sheet(isPresented: $showAbout) {
            VStack(spacing: 18) {
                Artwork(.blossom).frame(width: 92, height: 92).clipShape(Circle())
                Text("About our guides").font(.display(24))
                Text("Lily and Norman are two synthesized English voices reading original scripts. You can listen without narration or follow along with captions and a transcript.")
                    .font(.display(16, weight: .regular)).multilineTextAlignment(.center).lineSpacing(4)
                PrimaryButton("Done") { showAbout = false }
            }
            .padding(24).foregroundStyle(foreground)
            .presentationDetents([.medium, .large])
            .presentationBackground(background)
        }
    }
    private func start(resume: Bool) {
        store.begin(practice, resume: resume, minutes: length, guide: guide)
    }
}

struct PinButton: View {
    let id: String
    let files: Set<String>
    let count: Int
    @State private var checking = false
    @State private var failed = false
    private var bytes: Int64 {
        files.compactMap(Library.audio).compactMap { try? $0.resourceValues(forKeys: [.fileSizeKey]).fileSize }
            .reduce(Int64(0)) { $0 + Int64($1) }
    }
    var dark = false
    @EnvironmentObject private var store: PracticeStore
    private var pinned: Bool { store.journal.pinned.contains(id) }

    var body: some View {
        Button {
            if pinned { store.journal.togglePin(id) }
            else { checking = true }
        } label: {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(checking ? "Checking audio…" : pinned ? "Downloaded" : "Download").font(.display(16))
                    let label = count == 1 ? "1 session" : "\(count) sessions"
                    Text("\(label) • \(ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)) included")
                        .font(.display(13, weight: .regular)).foregroundStyle(.secondary)
                        .multilineTextAlignment(.leading)
                }
                Spacer()
                if checking {
                    ProgressView().frame(width: 43, height: 43).accessibilityLabel("Checking included audio")
                } else {
                    Image(systemName: pinned ? "checkmark.icloud" : "icloud.and.arrow.down").font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(pinned ? .white : dark ? Color.white : .ink)
                    .frame(width: 43, height: 43)
                    .background(pinned ? Color(hex: 0x328842) : dark ? .midnight : .white, in: Circle())
                        .overlay(Circle().stroke(.primary.opacity(0.1)))
                }
            }
            .padding(18)
            .background(dark ? Color.indigoCard : .milk, in: .rect(cornerRadius: 10))
        }
        .buttonStyle(.plain)
        .disabled(checking)
        .accessibilityIdentifier(checking ? "download-checking" : "detail-download")
        .accessibilityValue(checking ? "Checking" : pinned ? "Available" : "Not saved")
        .task(id: checking) {
            guard checking else { return }
            let success = await AudioIntegrity.verified(files)
            // Hold this transient state for the UI test camera only.
            if store.isTest { try? await Task.sleep(for: .seconds(3)) }
            guard !Task.isCancelled else { return }
            checking = false
            if success {
                if !pinned { store.journal.togglePin(id) }
            } else { failed = true }
        }
        .alert("Audio couldn’t be verified", isPresented: $failed) {
            Button("OK") {}
        } message: { Text("A track is missing or damaged. This item hasn’t been added to Downloads.") }
        .accessibilityHint(pinned ? "Remove from Downloads" : "Keep in Downloads for quick offline access")
    }
}

struct LengthPicker: View {
    @Environment(\.dismiss) private var dismiss
    let values: [Int]
    @Binding var selected: Int
    var dark = false
    @State private var pending: Int?

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                Text("Choose a length").font(.display(22)).padding(.bottom, 8)
                ForEach(values, id: \.self) { value in
                    ChoiceRow(title: "\(value) min", selected: (pending ?? selected) == value, dark: dark) {
                        pending = value
                    }.accessibilityIdentifier("duration-" + String(value))
                }
                PrimaryButton("Apply") {
                    if let pending { selected = pending }
                    dismiss()
                }.accessibilityIdentifier("duration-apply")
            }.padding(.horizontal, 24).padding(.top, 35).padding(.bottom, 22)
        }
        .foregroundStyle(dark ? .white : Color.ink)
        .presentationDragIndicator(.visible)
        .presentationDetents([.height(CGFloat(169 + 72 * values.count)), .large])
        .presentationBackground(dark ? Color(hex: 0x11143e) : .white)
    }
}

struct TranscriptView: View {
    @Environment(\.dismiss) private var dismiss
    let practice: Practice
    var dark = false

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("Transcript").font(.display(25))
                Spacer()
                SymbolButton("xmark", "Close transcript", dark: dark, filled: false) { dismiss() }
            }.padding(.leading, 24).padding(.trailing, 12).padding(.top, 18)
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    Text(practice.title).font(.display(19)).accessibilityAddTraits(.isHeader)
                    ForEach(practice.cues, id: \.file) { cue in
                        Text(cue.text).font(.display(17, weight: .regular)).lineSpacing(5)
                    }
                }.frame(maxWidth: .infinity, alignment: .leading).padding(24).textSelection(.enabled)
            }
        }.foregroundStyle(dark ? .white : Color.ink).presentationBackground(dark ? Color.midnight : .white)
    }
}

struct CourseRow: View {
    let course: Pathway
    @EnvironmentObject private var store: PracticeStore
    private var done: Int { store.journal.completed(course).count }

    var body: some View {
        Button {
            if Library.programs.contains(course) { store.open(.program(course)) }
            else { store.open(.course(course)) }
        } label: {
            HStack(spacing: 14) {
                Artwork(course.art).frame(width: 81, height: 78).clipShape(.rect(cornerRadius: 12))
                VStack(alignment: .leading, spacing: 6) {
                    Text(course.title).font(.display(17)).multilineTextAlignment(.leading).lineLimit(2)
                    Text(done == 0 ? "Course • \(course.sessions.count) sessions" : "\(done) of \(course.sessions.count) complete")
                        .font(.display(14, weight: .regular)).foregroundStyle(.secondary)
                    if done > 0 { ProgressView(value: Double(done), total: Double(course.sessions.count)).tint(.action) }
                }
                Spacer(minLength: 4)
                Image(systemName: "chevron.right").font(.system(size: 14, weight: .bold)).foregroundStyle(.secondary)
            }.contentShape(Rectangle())
        }.buttonStyle(.plain).accessibilityIdentifier("course-" + course.id)
    }
}

struct CourseView: View {
    @EnvironmentObject private var store: PracticeStore
    let course: Pathway
    @State private var selected: Practice?
    @State private var minutes = 3
    @State private var showLength = false
    @State private var guide = GuideChoice.lily
    @State private var confirmLeave = false
    private var done: Set<String> { store.journal.completed(course) }
    private var next: Practice { selected ?? store.journal.next(course) }
    private var index: Int { (course.sessions.firstIndex(of: next.id) ?? 0) + 1 }
    private var enrolled: Bool { store.journal.activeCourse == course.id }
    private var allDone: Bool { done.count == course.sessions.count }

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    HeroBanner(art: course.art, id: course.id, summary: "\(course.title) • \(course.sessions.count) sessions\n\(course.subtitle)\nOpenHeadspace")
                        .padding(.horizontal, 8).padding(.top, 5)
                    VStack(alignment: .leading, spacing: 15) {
                        Text(course.title).font(.display(32)).tracking(-0.7)
                        Label("Course • \(course.sessions.count) sessions", systemImage: "square.stack.fill")
                            .font(.display(15, weight: .regular))
                        Text(course.subtitle).font(.display(17, weight: .regular)).lineSpacing(4)
                        if !done.isEmpty {
                            ProgressView(value: Double(done.count), total: Double(course.sessions.count)) {
                                Text("\(done.count) of \(course.sessions.count) complete").font(.display(14, weight: .medium))
                            }
                        }
                        SectionHeading("Choose your guide").padding(.top, 10)
                        GuideChoices(selection: $guide)
                        LinkRow("clock", "Choose a length", value: "\(minutes) min") { showLength = true }
                        Divider()
                        SectionHeading("Course Overview")
                        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 5), spacing: 14) {
                            ForEach(Array(course.practices.enumerated()), id: \.element.id) { index, practice in
                                Button {
                                    selected = practice
                                    if !practice.minutes.contains(minutes) { minutes = store.journal.length(for: practice) }
                                } label: {
                                    let complete = done.contains(practice.id)
                                    let current = next.id == practice.id
                                    VStack(spacing: 7) {
                                        Image(systemName: complete ? "checkmark.circle.fill" : current ? "play.circle.fill" : "circle")
                                            .font(.system(size: 33)).foregroundStyle(current ? Color.action : complete ? Color(hex: 0x178451) : .gray)
                                        Text("\(index + 1)").font(.display(12, weight: .medium))
                                    }.frame(maxWidth: .infinity).contentShape(Rectangle())
                                }.buttonStyle(.plain)
                                    .accessibilityLabel("Session \(index + 1), \(practice.title)")
                                    .accessibilityValue(done.contains(practice.id) ? "Complete" : "Available")
                                    .accessibilityAddTraits(next.id == practice.id ? .isSelected : [])
                                    .accessibilityIdentifier("session-" + practice.id)
                            }
                        }.padding(21).background(Color.milk, in: .rect(cornerRadius: 12))
                        PinButton(id: course.id, files: Set(course.practices.flatMap(\.files)), count: course.sessions.count)
                        SectionHeading("Sessions")
                        ForEach(Array(course.practices.enumerated()), id: \.element.id) { index, practice in
                            Button {
                                selected = practice
                                if !practice.minutes.contains(minutes) { minutes = store.journal.length(for: practice) }
                            } label: {
                                HStack(spacing: 12) {
                                    if done.contains(practice.id) {
                                        Image(systemName: "checkmark.circle.fill").foregroundStyle(Color.action)
                                            .frame(width: 26)
                                    } else {
                                        Text("\(index + 1)").frame(width: 26)
                                    }
                                    Text(practice.title).multilineTextAlignment(.leading)
                                    Spacer()
                                    ChoiceMark(selected: practice.id == next.id)
                                }.font(.display(16, weight: .medium)).frame(minHeight: 42).contentShape(Rectangle())
                            }.buttonStyle(.plain).accessibilityIdentifier("lesson-" + practice.id)
                        }
                        if enrolled {
                            OutlineButton("Leave course") { confirmLeave = true }
                        }
                        SectionHeading("Related").padding(.top, 10)
                        ForEach(Library.courses.filter { $0.id != course.id }) { related in
                            CourseRow(course: related)
                        }
                    }.padding(24)
                }
            }
            PrimaryButton(allDone ? "Replay session \(index)" : (index == 1 && done.isEmpty ? "Begin course" : "Play session \(index)"), symbol: "play.fill") {
                store.begin(next, course: course, minutes: minutes, guide: guide)
                selected = nil
            }.padding(.horizontal, 24).padding(.vertical, 12).accessibilityIdentifier("course-play")
        }
        .onAppear { minutes = store.journal.length(for: next); guide = GuideChoice(guided: store.journal.guided, alternate: store.journal.alternate) }
        .onChange(of: next.id) { _, _ in
            if !next.minutes.contains(minutes) { minutes = store.journal.length(for: next) }
        }
        .sheet(isPresented: $showLength) { LengthPicker(values: next.minutes, selected: $minutes) }
        .confirmationDialog("Leave this course?", isPresented: $confirmLeave, titleVisibility: .visible) {
            Button("Leave course", role: .destructive) { store.journal.activeCourse = nil; store.back() }
        } message: { Text("Your completed sessions will stay in your history.") }
    }
}
