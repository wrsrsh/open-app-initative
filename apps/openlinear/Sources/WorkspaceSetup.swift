import SwiftUI

struct WorkspaceSetup: View {
    @EnvironmentObject private var desk: LinearDesk
    private struct Presentation: Identifiable {
        let id = UUID()
        let checkpoint: WorkspaceSetupDraft?
    }

    @State private var presentation: Presentation?
    @State private var confirmDiscard = false

    private func resume(_ draft: WorkspaceSetupDraft) -> some View {
        ScrollView {
            VStack(spacing: 24) {
                LinearMark(size: 82)
                    .shadow(color: .black.opacity(0.15), radius: 28, y: 12)
                VStack(spacing: 7) {
                    Text("Continue setup").font(.title2.weight(.semibold))
                    Text("Your draft is saved on this iPhone. You can still change any choice before opening your workspace.")
                        .font(.subheadline).foregroundStyle(.secondary)
                }.multilineTextAlignment(.center)
                VStack(alignment: .leading, spacing: 16) {
                    Label(draft.identity.name, systemImage: "square.grid.2x2")
                        .font(.headline).accessibilityIdentifier("intro.savedName")
                    Divider()
                    Label(draft.step.resumeTitle ?? "Workspace details", systemImage: "bookmark")
                        .accessibilityIdentifier("intro.savedStep")
                    Label((draft.identity.issuePrefix ?? draft.identity.suggested) + "-1", systemImage: "number")
                        .accessibilityIdentifier("intro.savedPrefix")
                    Label(draft.region, systemImage: "calendar")
                        .accessibilityIdentifier("intro.savedRegion")
                    Label(draft.theme, systemImage: "circle.lefthalf.filled")
                        .accessibilityIdentifier("intro.savedTheme")
                }
                .frame(maxWidth: .infinity, alignment: .leading).font(.subheadline)
                .padding(20).background(.regularMaterial, in: RoundedRectangle(cornerRadius: 14))
                .overlay { RoundedRectangle(cornerRadius: 14).stroke(LinearColor.separator) }
                VStack(spacing: 6) {
                    Button { presentation = Presentation(checkpoint: draft) } label: {
                        Text("Resume setup").font(.headline).frame(maxWidth: .infinity, minHeight: 42)
                    }
                    .buttonStyle(.borderedProminent).accessibilityIdentifier("intro.resume")
                    Button("Discard saved setup", role: .destructive) { confirmDiscard = true }
                        .frame(minHeight: 44).accessibilityIdentifier("intro.discard")
                }
            }
            .frame(maxWidth: 420).padding(.horizontal, 24).padding(.vertical, 34)
            .frame(maxWidth: .infinity)
        }
        .alert("Discard saved setup?", isPresented: $confirmDiscard) {
            Button("Cancel", role: .cancel) {}
            Button("Discard draft", role: .destructive) { desk.discardSetup(draft.id) }
        } message: {
            Text("This removes your setup choices for \(draft.identity.name) from this iPhone.")
        }
    }

    var body: some View {
        ZStack {
            Canvas { context, size in
                for x in stride(from: CGFloat(0), to: size.width, by: 24) {
                    for y in stride(from: CGFloat(0), to: size.height, by: 24) {
                        context.fill(Path(ellipseIn: CGRect(x: x, y: y, width: 1.7, height: 1.7)),
                                     with: .color(.secondary.opacity(0.26)))
                    }
                }
            }.ignoresSafeArea()
            if let draft = desk.savedSetup {
                resume(draft)
            } else {
                welcome
            }
        }
        .sheet(item: $presentation, onDismiss: { desk.finishSetup() }) { item in
            SetupFlow(resuming: item.checkpoint).environmentObject(desk)
        }
    }

    private var welcome: some View {
        VStack(spacing: 0) {
            Spacer()
            LinearMark(size: 210)
                .shadow(color: .black.opacity(0.21), radius: 40, y: 11)
            Text("Welcome to").font(.system(size: 17)).foregroundStyle(.secondary).padding(.top, 62)
            Text("OpenLinear").font(.system(size: 24, weight: .medium)).padding(.top, 5)
            Spacer()
            Button { presentation = Presentation(checkpoint: nil) } label: {
                Text("Get started").font(.headline).foregroundStyle(.primary)
                    .frame(maxWidth: .infinity, minHeight: 55)
            }
            .glassEffect(.regular.interactive(), in: RoundedRectangle(cornerRadius: 18))
            .foregroundStyle(.primary)
            .accessibilityIdentifier("intro.begin")
        }.padding(.horizontal, 20).padding(.bottom, 12)
    }
}

private struct LinearMark: View {
    let size: CGFloat
    var body: some View {
        RoundedRectangle(cornerRadius: size * 0.22, style: .continuous)
            .fill(LinearGradient(colors: [Color(white: 0.16), Color(white: 0.05)], startPoint: .top, endPoint: .bottom))
            .overlay {
                Canvas { context, bounds in
                    let w = bounds.width
                    let disk = Path(ellipseIn: CGRect(x: w * 0.14, y: w * 0.14, width: w * 0.72, height: w * 0.72))
                    context.clip(to: disk)
                    context.fill(disk, with: .linearGradient(.init(colors: [.white, Color(white: 0.94), Color(white: 0.54), Color(white: 0.90)]),
                                                             startPoint: .zero, endPoint: .init(x: w * 0.3, y: w)))
                    for line in 0...3 {
                        let offset = w * (0.11 + CGFloat(line) * 0.11)
                        var path = Path()
                        path.move(to: .init(x: 0, y: offset))
                        path.addLine(to: .init(x: w, y: w + offset))
                        context.stroke(path, with: .color(Color(white: 0.09)), lineWidth: w * 0.039)
                    }
                }
            }
            .frame(width: size, height: size).accessibilityHidden(true)
    }
}

private struct SetupFlow: View {
    private typealias Step = WorkspaceSetupStage

    @EnvironmentObject private var desk: LinearDesk
    @Environment(\.dismiss) private var dismiss
    @State private var step = Step.choice
    @State private var localName = ""
    @State private var personal = "Alex"
    @State private var practice = SetupPractice()
    @State private var region = "United States"
    @State private var theme = "Light"
    @State private var teammates = Set<PracticeTeammate>()
    @State private var lesson = PullRequestLesson.draft
    @State private var preferences = SetupInboxPreferences()
    @State private var openCommands = false
    @State private var setupInfo = false
    @State private var writeFailed = false
    @State private var issuePrefix = ""
    @FocusState private var naming: Bool
    @FocusState private var editingPrefix: Bool

    private let revision: UUID?
    @State private var saveFailed = false

    init(resuming draft: WorkspaceSetupDraft?) {
        revision = draft?.id
        guard let draft else { return }
        _step = State(initialValue: draft.step)
        _localName = State(initialValue: draft.name)
        _personal = State(initialValue: draft.personal)
        _region = State(initialValue: draft.region)
        _theme = State(initialValue: draft.theme)
        _teammates = State(initialValue: draft.teammates)
        _lesson = State(initialValue: draft.lesson)
        _preferences = State(initialValue: draft.preferences)
        _issuePrefix = State(initialValue: draft.prefix)
    }

    private var checkpoint: WorkspaceSetupDraft {
        WorkspaceSetupDraft(step: step, name: localName, prefix: issuePrefix, personal: personal,
                            region: region, theme: theme, teammates: teammates, lesson: lesson,
                            preferences: preferences)
    }

    private func saveForLater() {
        do {
            try desk.saveSetup(checkpoint, replacing: revision)
            dismiss()
        } catch {
            saveFailed = true
        }
    }

    private var identity: WorkspaceIdentity { WorkspaceIdentity(name: localName, customPrefix: issuePrefix) }
    private var clean: String { identity.name }
    private var prefix: String { identity.issuePrefix ?? identity.suggested }
    private var profile: String {
        let name = personal.trimmingCharacters(in: .whitespacesAndNewlines)
        return name.isEmpty ? "You" : name
    }
    private var teammateNames: String {
        PracticeTeammate.allCases.filter(teammates.contains).map(\.rawValue).formatted(.list(type: .and))
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 22) {
                    Spacer(minLength: topInset)
                    switch step {
                    case .choice: choices
                    case .demo: demo
                    case .workspace: workspace
                    case .tour: welcome
                    case .theme: appearance
                    case .commands: commands
                    case .tools:
                        PullRequestStep(prefix: prefix, lesson: $lesson) { step = .team }
                    case .team:
                        LocalTeammatesStep(owner: $personal, selected: $teammates) { step = .updates }
                    case .updates:
                        IssuePreferencesStep(preferences: $preferences) { step = .finish }
                    case .finish: finish
                    case .issues: StarterIssueList { dismiss() }
                    }
                }
                .frame(maxWidth: 460).padding(.horizontal, 23).padding(.bottom, 45)
            }
            .id(step.rawValue)
            .scrollDismissesKeyboard(.interactively)
            .background {
                if step == .commands {
                    CommandGesture { openCommands.toggle() }.allowsHitTesting(false)
                }
            }
            .navigationTitle("OpenLinear")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button { dismiss() } label: { Image(systemName: "xmark") }
                        .accessibilityLabel("Close").accessibilityIdentifier("intro.close")
                }
                if step.resumeTitle != nil {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button(action: saveForLater) { Image(systemName: "bookmark") }
                            .disabled(!identity.canCreate)
                            .accessibilityLabel("Save for later")
                            .accessibilityHint("Keep these choices on this iPhone and return to the welcome screen.")
                            .accessibilityIdentifier("intro.pause")
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button { setupInfo = true } label: { Image(systemName: "info.circle") }
                        .accessibilityLabel("About local setup").accessibilityIdentifier("intro.info")
                }
            }
            .alert("Couldn’t save setup", isPresented: $saveFailed) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("Your choices are still here. Check this device’s storage and try again. A newer or unreadable draft won’t be overwritten.")
            }
            .alert("Couldn’t open the workspace", isPresented: $writeFailed) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("Your setup choices are still here. Check this device’s storage and try again.")
            }
            .alert("On this iPhone", isPresented: $setupInfo) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("Use the bookmark to save a named workspace for later. Close leaves your last saved draft unchanged. The region only changes date formatting. No account is created, and no invitations are sent.")
            }
            .safeAreaInset(edge: .bottom) {
                if step.rawValue >= Step.tour.rawValue && step != .issues {
                    HStack(spacing: 0) {
                        Button { back() } label: {
                            Image(systemName: "chevron.left").frame(width: 44, height: 44)
                        }
                        .buttonStyle(.plain).accessibilityLabel("Previous setup step").accessibilityIdentifier("intro.previous")
                        Spacer()
                        HStack(spacing: 14) {
                            ForEach(0..<7, id: \.self) { n in
                                Circle().fill(step.rawValue - Step.tour.rawValue == n ? Color.secondary : Color.secondary.opacity(0.17))
                                    .frame(width: 7, height: 7)
                            }
                        }
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel("Step \(step.rawValue - Step.tour.rawValue + 1) of 7")
                        .accessibilityIdentifier("intro.step")
                        Spacer()
                        Color.clear.frame(width: 44, height: 44)
                    }.padding(.horizontal, 18).padding(.vertical, 11)
                        .background(.thinMaterial)
                }
            }
        }
        .preferredColorScheme(theme == "Dark" ? .dark : .light)
    }

    private func accept(_ workspace: LinearWorkspace, showStarter: Bool) {
        do {
            try desk.acceptSetup(workspace)
            if showStarter { step = .issues }
            else { dismiss() }
        } catch {
            writeFailed = true
        }
    }

    private func back() {
        naming = false
        editingPrefix = false
        openCommands = false
        if step == .workspace {
            if revision != nil { dismiss(); return }
            practice.cancel()
            step = .choice
        }
        else if let previous = Step(rawValue: step.rawValue - 1) { step = previous }
    }

    private var topInset: CGFloat {
        switch step {
        case .issues: 0
        case .choice, .demo: 104
        case .workspace: naming || editingPrefix ? 0 : 27
        case .tour: 117
        case .theme, .commands: 81
        case .tools, .updates: 21
        case .finish: 16
        default: 68
        }
    }

    private var practiceMark: some View {
        Circle().fill(.primary).frame(width: 41, height: 41)
            .overlay {
                Canvas { context, size in
                    for n in 1...3 {
                        let offset = size.width * CGFloat(n) * 0.14
                        var path = Path()
                        path.move(to: CGPoint(x: 0, y: offset))
                        path.addLine(to: CGPoint(x: size.width, y: size.height + offset))
                        context.stroke(path, with: .color(Color(uiColor: .systemBackground)), lineWidth: 2.7)
                    }
                }.clipShape(Circle())
            }
            .accessibilityHidden(true)
            .padding(.bottom, 15)
    }

    private var choices: some View {
        VStack(spacing: 14) {
            practiceMark
            Text("OpenLinear practice").font(.title3.weight(.medium))
            Text("Use fictional examples or create a private workspace on this iPhone.")
                .font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.center)
            primary("Try the demo", id: "intro.demo") { accept(.example(), showStarter: false) }
            secondary("Continue with sample email", id: "intro.practice") {
                practice.cancel()
                step = .demo
            }
            secondary("Create a new workspace", id: "intro.workspace") {
                practice.cancel()
                step = .workspace
            }
            secondary("How local setup works", id: "intro.localHelp") { setupInfo = true }
        }
        .frame(maxWidth: 288)
    }

    private var demo: some View {
        VStack(spacing: 16) {
            practiceMark
            if practice.stage == .address {
                Text("Choose a sample email").font(.title3.weight(.medium))
                Text("Only fictional addresses are available. No email will be sent.")
                    .font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.center)
                sampleSelector(code: false)
                secondary("Continue with sample email", id: "intro.emailNext") { practice.advance() }
                    .disabled(practice.profile == nil)
            } else if let profile = practice.profile {
                Text("Check the example code").font(.title3.weight(.medium))
                VStack(spacing: 4) {
                    Text("Use \(profile.code) for this local exercise.")
                    Text(profile.address).fontWeight(.medium)
                }.font(.subheadline).multilineTextAlignment(.center)
                sampleSelector(code: true)
                if practice.mismatch {
                    Text("That example code belongs to a different profile. Try \(profile.code).")
                        .font(.footnote).foregroundStyle(.red).multilineTextAlignment(.center)
                        .accessibilityIdentifier("intro.mismatch")
                }
                primary("Continue with sample code", id: "intro.openDemo") {
                    practice.advance()
                    if practice.stage == .complete {
                        personal = profile.rawValue
                        step = .workspace
                    }
                }
                .disabled(practice.selection == nil)
                .opacity(practice.selection == nil ? 0.72 : 1)
            }
            Button("Back to options") { practice.cancel(); step = .choice }
                .font(.subheadline.weight(.medium)).frame(minHeight: 44)
                .buttonStyle(.plain).accessibilityIdentifier("intro.back")
        }
        .frame(maxWidth: 288)
    }

    private func sampleSelector(code: Bool) -> some View {
        let selected = code ? practice.selection?.code : practice.profile?.address
        let placeholder = code ? "Select code" : "Select an example address"
        return Menu {
            ForEach(SetupPractice.Identity.allCases) { identity in
                Button(code ? identity.code : identity.address) { practice.choose(identity) }
            }
        } label: {
            HStack {
                Text(selected ?? placeholder)
                    .font(code ? .system(size: 19, design: .monospaced) : .subheadline)
                    .foregroundStyle(selected == nil ? Color.secondary : Color.primary)
                    .frame(maxWidth: .infinity, alignment: code ? .center : .leading)
                Image(systemName: "chevron.down").font(.caption).foregroundStyle(.secondary)
            }
            .padding(.horizontal, 12).frame(minHeight: 49)
            .overlay { RoundedRectangle(cornerRadius: 6).stroke(LinearColor.separator) }
            .contentShape(Rectangle())
        }
        .accessibilityLabel(selected ?? placeholder)
        .accessibilityIdentifier(code ? "intro.demoCode" : "intro.address")
    }

    private var workspace: some View {
        VStack(spacing: 20) {
            if !naming && !editingPrefix {
                HStack(alignment: .top) {
                    Button("Back") { back() }.buttonStyle(.plain)
                        .frame(minWidth: 44, minHeight: 44).accessibilityIdentifier("intro.workspaceBack")
                    Spacer()
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Local profile").foregroundStyle(.secondary)
                        Text(practice.profile?.address ?? profile).fontWeight(.medium).lineLimit(1)
                    }
                }.font(.subheadline).frame(minHeight: 43)
            }
            intro("Create a new workspace", "Keep your issues, projects and cycles together in a private workspace on this iPhone.")
                .padding(.vertical, 10)
            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 7) {
                    Text("Workspace Name").font(.subheadline.weight(.medium))
                    TextField("Workspace name", text: $localName)
                        .autocorrectionDisabled().focused($naming).submitLabel(.done).onSubmit { naming = false }
                        .padding(.horizontal, 12).frame(minHeight: 44)
                        .overlay { RoundedRectangle(cornerRadius: 6).stroke(LinearColor.separator) }
                        .accessibilityIdentifier("intro.name")
                }
                prefixInput
                Divider()
                HStack(alignment: .center, spacing: 10) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Date format").fontWeight(.medium)
                        Text(region == "United States" ? "03/14/2026" : "14/03/2026")
                            .foregroundStyle(.secondary).font(.footnote).monospacedDigit()
                            .accessibilityIdentifier("intro.dateExample")
                    }
                    Spacer(minLength: 0)
                    Menu {
                        ForEach(["United States", "European Union"], id: \.self) { location in
                            Button { region = location } label: {
                                if region == location { Label(location, systemImage: "checkmark") }
                                else { Text(location) }
                            }
                        }
                    } label: {
                        HStack(spacing: 6) {
                            Text(region)
                            Image(systemName: "chevron.down").font(.caption)
                        }
                        .lineLimit(1).minimumScaleFactor(0.75)
                        .padding(.horizontal, 12).frame(minHeight: 38)
                        .overlay { RoundedRectangle(cornerRadius: 6).stroke(LinearColor.separator) }
                        .foregroundStyle(.primary)
                    }
                    .accessibilityIdentifier("intro.region")
                }.font(.subheadline)
                if region != "United States" {
                    Text("Dates use day, month, year. Changing the region only affects formatting. Your workspace stays on this iPhone.")
                        .font(.footnote).foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("intro.regionInfo")
                }
            }
            .padding(18).background(Color(uiColor: .systemBackground), in: RoundedRectangle(cornerRadius: 9))
            .overlay { RoundedRectangle(cornerRadius: 9).stroke(LinearColor.separator) }
            .shadow(color: .black.opacity(0.09), radius: 12, y: 5)
            primary("Create workspace", id: "intro.create") {
                naming = false
                editingPrefix = false
                step = .tour
            }
            .disabled(!identity.canCreate).opacity(identity.canCreate ? 1 : 0.76)
        }
    }

    private var prefixInput: some View {
        VStack(alignment: .leading, spacing: 7) {
            Text("Issue prefix").font(.subheadline.weight(.medium))
            HStack(spacing: 8) {
                TextField(identity.suggested, text: $issuePrefix)
                    .keyboardType(.asciiCapable).textInputAutocapitalization(.characters).autocorrectionDisabled()
                    .focused($editingPrefix).submitLabel(.done).onSubmit { editingPrefix = false }
                    .accessibilityLabel("Issue prefix").accessibilityIdentifier("intro.prefix")
                if !issuePrefix.isEmpty {
                    Button {
                        issuePrefix = ""
                        editingPrefix = false
                    } label: {
                        Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
                            .frame(width: 38, height: 44).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain).accessibilityLabel("Use automatic prefix")
                    .accessibilityIdentifier("intro.resetPrefix")
                }
                if let code = identity.issuePrefix {
                    Text(code + "-1").foregroundStyle(.secondary).font(.system(.subheadline, design: .monospaced))
                        .fixedSize().accessibilityIdentifier("intro.exampleKey")
                }
            }
            .padding(.horizontal, 12).frame(minHeight: 44)
            .overlay { RoundedRectangle(cornerRadius: 6).stroke(identity.issuePrefix == nil ? Color.red : LinearColor.separator) }
            if identity.issuePrefix == nil {
                Text("Use one to five letters A–Z or digits.").font(.footnote).foregroundStyle(.red)
                    .accessibilityIdentifier("intro.invalidPrefix")
            }
        }
    }

    private var welcome: some View {
        VStack(spacing: 27) {
            LinearMark(size: 105)
            Text("Welcome to OpenLinear").font(.system(size: 32, weight: .medium))
                .tracking(-0.9).minimumScaleFactor(0.85).lineLimit(1)
            Text("Bring your roadmap, active projects and team’s issues together in one workspace.")
                .lineSpacing(4).foregroundStyle(.secondary).multilineTextAlignment(.center)
            primary("Get started", id: "intro.tour") { step = .theme }
        }
    }

    private var appearance: some View {
        VStack(spacing: 24) {
            intro("Choose your style", "You can change your appearance later in Settings.")
            HStack(spacing: 0) {
                ForEach(["Light", "Dark"], id: \.self) { value in
                    Button {
                        theme = value
                    } label: {
                        VStack(spacing: 12) {
                            WorkspaceAppearanceSample(dark: value == "Dark", selected: theme == value)
                            Text(value).font(.subheadline.bold()).foregroundStyle(.primary)
                        }
                        .padding(.horizontal, 17).padding(.vertical, 32).background(theme == value ? LinearColor.fill : .clear)
                    }.buttonStyle(.plain).accessibilityIdentifier("intro." + value)
                        .accessibilityAddTraits(theme == value ? .isSelected : [])
                }
            }.overlay { RoundedRectangle(cornerRadius: 8).stroke(LinearColor.separator) }
            primary("Continue", id: "intro.appearance") { step = .commands }
        }
    }

    private var commands: some View {
        VStack(spacing: 22) {
            intro("Meet the command menu", "Find issues or start work directly from Search.")
            Button {
                openCommands.toggle()
            } label: {
                VStack(spacing: 15) {
                    Text("Try opening the command menu").font(.subheadline.weight(.medium))
                    Label("Tap with two fingers", systemImage: "hand.tap").font(.system(size: 23, weight: .medium))
                    Text("Or use ⌘ K on a keyboard").font(.subheadline).foregroundStyle(.secondary)
                }
                .foregroundStyle(.primary).frame(maxWidth: .infinity, minHeight: 164)
                .background(Color(uiColor: .systemBackground), in: RoundedRectangle(cornerRadius: 10))
                .overlay { RoundedRectangle(cornerRadius: 10).stroke(LinearColor.separator) }
            }.buttonStyle(.plain).accessibilityIdentifier("intro.shortcut").keyboardShortcut("k", modifiers: .command)
            if openCommands {
                VStack(alignment: .leading, spacing: 18) {
                    Button("Change appearance", systemImage: "circle.lefthalf.filled") { step = .theme }
                    Button("Edit workspace name", systemImage: "pencil") { step = .workspace }
                }
            }
            Button("Continue") { step = .tools }
                .buttonStyle(.bordered).buttonBorderShape(.roundedRectangle(radius: 7))
                .controlSize(.large).accessibilityIdentifier("intro.commands")
        }
    }

    private var finish: some View {
        VStack(spacing: 21) {
            intro("You’re good to go", "Explore the sidebar and try creating your first issue.")
            VStack(alignment: .leading, spacing: 0) {
                setupRow("Get to know " + clean,
                         "Your issues start with " + prefix + "-1. Use the sidebar to find your team and projects.",
                         icon: "person.crop.square", key: "workspace")
                Divider()
                let people = teammates.isEmpty
                    ? "Assign issues to yourself or add teammates later in Settings."
                    : "Assign issues to " + teammateNames + " or to yourself."
                setupRow("Organize your team", people, icon: "person.2", key: "team")
                Divider()
                setupRow("Check your Inbox", preferences.summary, icon: "tray", key: "updates")
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .overlay { RoundedRectangle(cornerRadius: 8).stroke(LinearColor.separator) }
            primary("Open workspace", id: "intro.open") {
                guard let workspace = checkpoint.makeWorkspace() else { writeFailed = true; return }
                accept(workspace, showStarter: true)
            }
            Button("Save for later", systemImage: "bookmark", action: saveForLater)
                .frame(minHeight: 44).accessibilityIdentifier("intro.saveReview")
            Text(revision == nil ? "Opening saves your workspace on this iPhone. Close to leave setup without saving."
                                 : "Opening replaces your draft with this workspace. Close to keep your last saved draft.")
                .font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.center)
                .accessibilityIdentifier("intro.saveInfo")
        }
    }

    private func setupRow(_ title: String, _ detail: String, icon: String, key: String) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Label(title, systemImage: icon).font(.system(size: 16, weight: .medium)).lineLimit(2)
            Text(detail).font(.body).foregroundStyle(.primary.opacity(0.80)).lineSpacing(4)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 20).padding(.vertical, 22)
        .accessibilityElement(children: .combine).accessibilityIdentifier("intro.summary." + key)
    }

    private func intro(_ title: String, _ body: String) -> some View {
        VStack(spacing: 15) {
            Text(title).font(.system(size: 26, weight: .medium)).tracking(-0.45)
            Text(body).foregroundStyle(.secondary).lineSpacing(2)
        }.multilineTextAlignment(.center)
    }

    private func primary(_ title: String, id: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title).font(.system(size: 16, weight: .medium)).foregroundStyle(.white)
                .frame(maxWidth: .infinity, minHeight: 48)
                .background(LinearColor.violet, in: RoundedRectangle(cornerRadius: 7))
        }.accessibilityIdentifier(id)
    }

    private func secondary(_ title: String, id: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title).font(.system(size: 16, weight: .medium)).foregroundStyle(.primary)
                .frame(maxWidth: .infinity, minHeight: 48)
                .overlay { RoundedRectangle(cornerRadius: 7).stroke(LinearColor.separator) }
        }.accessibilityIdentifier(id)
    }
}
