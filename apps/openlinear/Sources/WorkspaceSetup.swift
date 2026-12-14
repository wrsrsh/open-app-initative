import SwiftUI

struct WorkspaceSetup: View {
    @EnvironmentObject private var desk: LinearDesk
    @State private var sheet = false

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
            VStack(spacing: 0) {
                Spacer()
                LinearMark(size: 210)
                    .shadow(color: .black.opacity(0.21), radius: 40, y: 11)
                Text("Welcome to").font(.system(size: 17)).foregroundStyle(.secondary).padding(.top, 62)
                Text("OpenLinear").font(.system(size: 24, weight: .medium)).padding(.top, 5)
                Spacer()
                Button { sheet = true } label: {
                    Text("Get started").font(.headline).foregroundStyle(.primary)
                        .frame(maxWidth: .infinity, minHeight: 55)
                }
                .glassEffect(.regular.interactive(), in: RoundedRectangle(cornerRadius: 18))
                .foregroundStyle(.primary)
                .accessibilityIdentifier("intro.begin")
            }.padding(.horizontal, 20).padding(.bottom, 12)
        }
        .sheet(isPresented: $sheet) { SetupFlow().environmentObject(desk) }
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
    private enum Step: Int {
        case choice, demo, workspace, tour, theme, commands, tools, team, updates, finish, issues
    }

    @EnvironmentObject private var desk: LinearDesk
    @Environment(\.dismiss) private var dismiss
    @State private var step = Step.choice
    @State private var localName = ""
    @State private var personal = "Alex"
    @State private var alias = ""
    @State private var region = "United States"
    @State private var theme = "Light"
    @State private var member = ""
    @State private var notify = true
    @State private var changes = false
    @State private var openCommands = false
    @State private var setupInfo = false
    @State private var tip = true
    @State private var initialWorkspace: LinearWorkspace?
    @State private var firstTab = "Active"
    @FocusState private var naming: Bool
    private var clean: String { localName.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var prefix: String {
        let value = LinearWorkspace.identifier(clean)
        return value.isEmpty ? "APP" : String(value.prefix(3))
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
                    case .tools: tools
                    case .team: teammates
                    case .updates: preferences
                    case .finish: finish
                    case .issues: issues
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
                ToolbarItem(placement: .topBarTrailing) {
                    Button { setupInfo = true } label: { Image(systemName: "info.circle") }
                        .accessibilityLabel("About local setup").accessibilityIdentifier("intro.info")
                }
            }
            .alert("On this iPhone", isPresented: $setupInfo) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("Workspace data is stored here. The region only changes date formatting. No account is created, and no invitations are sent.")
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
                        Spacer()
                        Color.clear.frame(width: 44, height: 44)
                    }.padding(.horizontal, 18).padding(.vertical, 15)
                }
            }
        }
        .preferredColorScheme(theme == "Dark" ? .dark : .light)
    }

    private func back() {
        naming = false
        openCommands = false
        if step == .workspace { step = .choice }
        else if let previous = Step(rawValue: step.rawValue - 1) { step = previous }
    }

    private var topInset: CGFloat {
        switch step {
        case .issues: 0
        case .workspace: naming ? 0 : 18
        case .tour: 117
        case .theme, .commands: 92
        case .finish: 16
        default: 68
        }
    }

    private var choices: some View {
        VStack(spacing: 15) {
            LinearMark(size: 60).padding(.bottom, 9)
            Text("Choose a workspace").font(.title2.weight(.medium))
            Text("Explore fictional issues or start a private workspace. No account is needed.")
                .foregroundStyle(.secondary).multilineTextAlignment(.center).padding(.bottom, 8)
            primary("Try the demo", id: "intro.demo") { desk.begin(.example()) }
            secondary("Create a new workspace", id: "intro.workspace") { step = .workspace }
            secondary("Practice a demo code", id: "intro.practice") { step = .demo }
        }
    }

    private var demo: some View {
        VStack(spacing: 15) {
            LinearMark(size: 50)
            Text("Demo code").font(.title2)
            Text("Type DEMO to open the example workspace. This exercise runs locally. Do not enter a personal code.")
                .multilineTextAlignment(.center).foregroundStyle(.secondary)
            TextField("DEMO", text: $alias)
                .textInputAutocapitalization(.characters).autocorrectionDisabled()
                .multilineTextAlignment(.center).font(.system(size: 20, design: .monospaced))
                .textFieldStyle(.roundedBorder).accessibilityIdentifier("intro.demoCode")
                .onChange(of: alias) { _, text in
                    if text.count > 4 { alias = String(text.prefix(4)) }
                }
            primary("Open demo", id: "intro.openDemo") { desk.begin(.example()) }
                .disabled(alias.uppercased() != "DEMO")
            Button("Back") { alias = ""; step = .choice }.accessibilityIdentifier("intro.back")
        }
    }

    private var workspace: some View {
        VStack(spacing: 20) {
            if !naming {
                HStack(alignment: .top) {
                    Button("Back") { back() }.buttonStyle(.plain).accessibilityIdentifier("intro.workspaceBack")
                    Spacer()
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Local profile").foregroundStyle(.secondary)
                        Text(personal.isEmpty ? "You" : personal).fontWeight(.medium).lineLimit(1)
                    }
                }.font(.subheadline).frame(minHeight: 43)
            }
            intro("Create a new workspace", "Bring your issues, projects and cycles together in a private workspace on this iPhone.")
                .padding(.bottom, 11)
            VStack(alignment: .leading, spacing: 14) {
                Text("Workspace Name").font(.subheadline.weight(.medium))
                TextField("Workspace name", text: $localName).textFieldStyle(.roundedBorder)
                    .focused($naming).submitLabel(.done).onSubmit { naming = false }
                    .accessibilityIdentifier("intro.name")
                Text("Issue identifier").font(.subheadline.weight(.medium))
                Text(prefix + "-1").foregroundStyle(.secondary).font(.system(.body, design: .monospaced))
                    .frame(maxWidth: .infinity, alignment: .leading).padding(9)
                    .background(LinearColor.fill, in: RoundedRectangle(cornerRadius: 5))
                Divider()
                HStack {
                    Text("Date format").foregroundStyle(.secondary)
                    Spacer()
                    Menu {
                        Button("United States") { region = "United States" }
                        Button("European Union") { region = "European Union" }
                    } label: { Label(region, systemImage: "chevron.down") }
                        .accessibilityIdentifier("intro.region")
                }.font(.subheadline)
                Text(region == "United States" ? "Example date  03/14/2026" : "Example date  14/03/2026")
                    .foregroundStyle(.secondary).font(.footnote)
            }
            .padding(18).background(Color(uiColor: .systemBackground), in: RoundedRectangle(cornerRadius: 9))
            .overlay { RoundedRectangle(cornerRadius: 9).stroke(LinearColor.separator) }
            .shadow(color: .black.opacity(0.06), radius: 10, y: 4)
            primary("Create workspace", id: "intro.create") { step = .tour }.disabled(clean.isEmpty)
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

    private var tools: some View {
        VStack(spacing: 23) {
            Image(systemName: "link").font(.largeTitle)
            intro("Connect your work", "Copy a local issue link, reference a project, or share a Markdown description.")
            VStack(alignment: .leading, spacing: 16) {
                Label("Local links open this workspace", systemImage: "checkmark")
                Label("No external accounts are connected", systemImage: "checkmark")
            }.padding(18).background(LinearColor.surface, in: RoundedRectangle(cornerRadius: 10))
            primary("Continue offline", id: "intro.tools") { step = .team }
        }
    }

    private var teammates: some View {
        VStack(spacing: 20) {
            intro("Set up your team", "Add local names to assign issues. No emails or invitations will be sent.")
            TextField("Your name", text: $personal).textFieldStyle(.roundedBorder)
            TextField("Optional teammate", text: $member).textFieldStyle(.roundedBorder)
            primary("Continue", id: "intro.teammates") { step = .updates }
            Button("I’ll do this later") { member = ""; step = .updates }.accessibilityIdentifier("intro.skip")
        }
    }

    private var preferences: some View {
        VStack(spacing: 24) {
            intro("Choose your updates", "Decide what appears in this workspace’s inbox.")
            VStack(spacing: 18) {
                Toggle("Issue assignments", isOn: $notify)
                Divider()
                Toggle("Project updates", isOn: $changes).accessibilityIdentifier("intro.updatesToggle")
            }.padding(20).background(LinearColor.surface, in: RoundedRectangle(cornerRadius: 11))
            primary("Continue", id: "intro.preferences") { step = .finish }
        }
    }

    private var finish: some View {
        VStack(spacing: 24) {
            intro("You’re good to go", "Use the sidebar to explore your workspace, then try creating your first issue.")
            VStack(alignment: .leading, spacing: 18) {
                setupRow("Set up your teams", "Add local teammates and assign the first issues.", icon: "person.crop.square")
                Divider()
                setupRow("Organize your projects", "Group related issues and choose a lead and target date.", icon: "cube")
                Divider()
                setupRow("Plan your cycle", "Schedule the work your team will focus on next.", icon: "calendar")
            }.padding(21).overlay { RoundedRectangle(cornerRadius: 9).stroke(LinearColor.separator) }
            primary("Open workspace", id: "intro.open") { initialWorkspace = tutorial; step = .issues }
        }
    }

    private func setupRow(_ title: String, _ detail: String, icon: String) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            Label(title, systemImage: icon).font(.system(size: 16, weight: .medium))
            Text(detail).font(.body).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        }
    }

    private var issues: some View {
        let data = initialWorkspace ?? tutorial
        let visible = data.visible(firstTab == "All issues" ? .all : firstTab == "Active" ? .active : .backlog)
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label(clean, systemImage: "square.grid.2x2").font(.subheadline.weight(.medium))
                Spacer()
                Image(systemName: "sidebar.right").foregroundStyle(.secondary)
            }
            LinearTabs(labels: ["All issues", "Active", "Backlog"], selected: $firstTab)
                .padding(.horizontal, -18)
            Divider()
            HStack {
                IssueStateIcon(value: firstTab == "Backlog" ? .backlog : .todo)
                Text(firstTab == "Backlog" ? "Backlog" : visible.allSatisfy { $0.status == .todo } ? "Todo" : "Issues")
                Text(String(visible.count)).foregroundStyle(.secondary)
            }.font(.subheadline.weight(.medium))
            if visible.isEmpty { Text("No issues").foregroundStyle(.secondary) }
            ForEach(visible) { item in
                HStack(spacing: 11) {
                    Menu {
                        ForEach(Workflow.allCases) { state in
                            Button(state.rawValue) {
                                var revised = item
                                revised.status = state
                                initialWorkspace?.save(revised)
                            }
                        }
                    } label: { IssueStateIcon(value: item.status) }
                    Text(item.title).font(.subheadline)
                    Spacer()
                    TeamAvatar(person: nil, size: 19)
                }.frame(minHeight: 27)
            }
            if tip {
                WorkspaceTip { tip = false }
            } else { primary("Go to Inbox", id: "intro.inbox") { desk.begin(data) } }
        }
    }

    private var tutorial: LinearWorkspace {
        var data = LinearWorkspace.local(name: clean, team: clean, prefix: prefix,
                                         user: personal.isEmpty ? "You" : personal, theme: theme)
        if !member.isEmpty { data.members.append(.init(id: "teammate", name: member, hue: 0.13)) }
        data.notifyAssigned = notify
        data.notifyProjects = changes
        data.regionalDates = region
        return data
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
