import SwiftUI

struct WorkspaceSetup: View {
    @EnvironmentObject private var desk: LinearDesk
    @State private var sheet = false

    var body: some View {
        ZStack {
            Canvas { context, size in
                for x in stride(from: CGFloat(0), to: size.width, by: 20) {
                    for y in stride(from: CGFloat(0), to: size.height, by: 20) {
                        context.fill(Path(ellipseIn: CGRect(x: x, y: y, width: 1.7, height: 1.7)),
                                     with: .color(.secondary.opacity(0.12)))
                    }
                }
            }.ignoresSafeArea()
            VStack(spacing: 0) {
                Spacer()
                LinearMark(size: 194)
                    .shadow(color: .black.opacity(0.16), radius: 40, y: 12)
                Text("Welcome to").font(.system(size: 17)).foregroundStyle(.secondary).padding(.top, 51)
                Text("OpenLinear").font(.system(size: 24, weight: .medium)).padding(.top, 5)
                Spacer()
                Button { sheet = true } label: {
                    Text("Get started").font(.headline).foregroundStyle(.primary)
                        .frame(maxWidth: .infinity, minHeight: 55)
                }
                .glassEffect(.regular.interactive(), in: Capsule())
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
                    context.fill(disk, with: .linearGradient(.init(colors: [.white, .gray, .white]),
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
    @State private var tip = true
    private var clean: String { localName.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var prefix: String {
        let value = LinearWorkspace.identifier(clean)
        return value.isEmpty ? "APP" : String(value.prefix(3))
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 22) {
                    Spacer(minLength: step == .workspace || step == .issues ? 7 : 64)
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
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle("OpenLinear · On this device")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button { dismiss() } label: { Image(systemName: "xmark") }
                        .accessibilityLabel("Close").accessibilityIdentifier("intro.close")
                }
            }
            .safeAreaInset(edge: .bottom) {
                if step.rawValue >= Step.tour.rawValue && step != .issues {
                    HStack(spacing: 12) {
                        ForEach(0..<7, id: \.self) { n in
                            Circle().fill(step.rawValue - Step.tour.rawValue == n ? Color.secondary : Color.secondary.opacity(0.2))
                                .frame(width: 7, height: 7)
                        }
                    }.padding(.vertical, 22)
                }
            }
        }
        .preferredColorScheme(theme == "Dark" ? .dark : .light)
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
            intro("Create a new workspace", "Keep projects, cycles, and issues together on this iPhone.")
            VStack(alignment: .leading, spacing: 14) {
                Text("Workspace Name").font(.subheadline.weight(.medium))
                TextField("Workspace name", text: $localName).textFieldStyle(.roundedBorder)
                    .accessibilityIdentifier("intro.name")
                Text("Issue identifier").font(.subheadline.weight(.medium))
                Text(prefix + "-1").foregroundStyle(.secondary).font(.system(.body, design: .monospaced))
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
                Text("Controls local date formatting. Your data stays on this device.")
                    .foregroundStyle(.secondary).font(.footnote)
            }
            .padding(17).background(LinearColor.surface, in: RoundedRectangle(cornerRadius: 12))
            primary("Create workspace", id: "intro.create") { step = .tour }.disabled(clean.isEmpty)
        }
    }

    private var welcome: some View {
        VStack(spacing: 27) {
            LinearMark(size: 96)
            intro("Welcome to OpenLinear", "Organize your product roadmap, track projects, and turn ideas into issues.")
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
                            HStack(spacing: 6) {
                                Rectangle().fill(Color.gray.opacity(0.24)).frame(width: 20)
                                VStack(alignment: .leading, spacing: 9) {
                                    ForEach(0..<5, id: \.self) { _ in
                                        Capsule().fill(Color.gray.opacity(0.31)).frame(height: 4)
                                    }
                                }
                            }
                            .padding(8).frame(height: 84).background(value == "Light" ? Color.white : Color(white: 0.12))
                            .clipShape(RoundedRectangle(cornerRadius: 6))
                            .overlay { RoundedRectangle(cornerRadius: 6).stroke(value == theme ? LinearColor.violet : .clear, lineWidth: 2) }
                            Text(value).font(.subheadline.bold()).foregroundStyle(.primary)
                        }
                        .padding(14).background(theme == value ? LinearColor.fill : .clear)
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
                Label("Search or type a command", systemImage: "magnifyingglass")
                    .font(.headline).foregroundStyle(.primary).frame(maxWidth: .infinity, minHeight: 70)
                    .background(LinearColor.surface, in: RoundedRectangle(cornerRadius: 10))
            }.accessibilityIdentifier("intro.shortcut").keyboardShortcut("k", modifiers: .command)
            if openCommands {
                VStack(alignment: .leading, spacing: 18) {
                    Button("Change appearance", systemImage: "circle.lefthalf.filled") { step = .theme }
                    Button("Edit workspace name", systemImage: "pencil") { step = .workspace }
                }
            }
            primary("Continue", id: "intro.commands") { step = .tools }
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
            intro("You’re good to go", "Explore the workspace and try creating an issue.")
            VStack(alignment: .leading, spacing: 20) {
                Label("Set up your teams", systemImage: "person.crop.square")
                Divider()
                Label("Organize issues into projects", systemImage: "cube")
                Divider()
                Label("Plan your cycle", systemImage: "calendar")
            }.padding(22).background(LinearColor.surface, in: RoundedRectangle(cornerRadius: 11))
            primary("Open workspace", id: "intro.open") { step = .issues }
        }
    }

    private var issues: some View {
        VStack(alignment: .leading, spacing: 20) {
            Label(clean, systemImage: "square.grid.2x2").font(.headline)
            Text("Active issues").font(.title2.bold())
            ForEach(tutorial.issues) { item in
                HStack {
                    IssueStateIcon(value: item.status)
                    Text(item.title)
                    Spacer()
                    TeamAvatar(person: nil)
                }
            }
            if tip {
                VStack(alignment: .leading, spacing: 15) {
                    Text("Active issues").font(.headline)
                    Text("This list contains work that’s ready to start or already in progress.")
                        .font(.subheadline).foregroundStyle(.secondary)
                    Button("Got it") { tip = false }.buttonStyle(.borderedProminent).accessibilityIdentifier("intro.gotIt")
                }.padding(17).background(LinearColor.surface, in: RoundedRectangle(cornerRadius: 10))
            } else { primary("Go to Inbox", id: "intro.inbox") { desk.begin(tutorial) } }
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
            Text(title).font(.system(size: 26, weight: .semibold)).tracking(-0.5)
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
