import SwiftUI
import PhotosUI

struct IssueProperties: View {
    @EnvironmentObject private var desk: LinearDesk
    @Binding var item: LinearIssue
    var compact = false
    @State private var due = false
    @State private var date = Date()
    @State private var newLabel = false
    @State private var label = ""
    private var book: LinearWorkspace { desk.workspace }

    var body: some View {
        Group {
            if compact {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) { basics; placement; metadata }.padding(.horizontal, 17)
                }
            } else {
                TagLayout { basics; placement; metadata }
            }
        }
        .buttonStyle(.plain)
        .sheet(isPresented: $due) {
            NavigationStack {
                VStack {
                    DatePicker("Due date", selection: $date, displayedComponents: .date)
                        .datePickerStyle(.graphical).padding(.horizontal)
                    Button("Remove due date", role: .destructive) { item.due = nil; due = false }
                }
                .navigationTitle("Due date").navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Cancel") { due = false } }
                    ToolbarItem(placement: .confirmationAction) { Button("Save") { item.due = date; due = false } }
                }
            }.presentationDetents([.height(520), .large])
        }
        .alert("New label", isPresented: $newLabel) {
            TextField("Label name", text: $label)
            Button("Add") {
                let value = label.trimmingCharacters(in: .whitespacesAndNewlines)
                if !value.isEmpty && !item.labels.contains(value) { item.labels.append(value) }
            }
            Button("Cancel", role: .cancel) {}
        }
    }

    @ViewBuilder private var basics: some View {
        Menu {
            ForEach(Workflow.allCases) { value in
                Button { item.status = value } label: { Label(value.rawValue, systemImage: value.icon) }
            }
        } label: {
            CapsuleTag { IssueStateIcon(value: item.status); Text(item.status.rawValue) }
        }.accessibilityIdentifier("property.status")
        Menu {
            ForEach(Priority.allCases) { value in Button(value.rawValue) { item.priority = value } }
        } label: {
            CapsuleTag { PriorityBars(value: item.priority); Text(item.priority.rawValue) }
        }.accessibilityIdentifier("property.priority")
        Menu {
            Button("Unassigned") { item.assignee = nil }
            ForEach(book.members) { person in Button(person.name) { item.assignee = person.id } }
        } label: {
            CapsuleTag {
                TeamAvatar(person: book.member(item.assignee), size: 17)
                Text(book.member(item.assignee)?.name ?? "Assignee")
            }
        }.accessibilityIdentifier("property.assignee")
    }

    @ViewBuilder private var placement: some View {
        Menu {
            Button("No project") { item.project = nil; item.milestone = nil }
            ForEach(book.activeProjects.filter { $0.team == item.team }) { project in
                Button(project.title, systemImage: project.icon) {
                    if item.project != project.id { item.project = project.id; item.milestone = nil }
                }
            }
        } label: {
            let project = book.project(item.project)
            CapsuleTag { Image(systemName: project?.icon ?? "cube"); Text(project?.title ?? "Project") }
        }.accessibilityIdentifier("property.project")
        if let project = book.project(item.project), !project.milestones.isEmpty {
            Menu {
                Button("No milestone") { item.milestone = nil }
                ForEach(project.milestones) { milestone in Button(milestone.title) { item.milestone = milestone.id } }
            } label: {
                CapsuleTag {
                    Image(systemName: "diamond")
                    Text(project.milestones.first { $0.id == item.milestone }?.title ?? "Milestone")
                }
            }.accessibilityIdentifier("property.milestone")
        }
    }

    @ViewBuilder private var metadata: some View {
        Menu {
            ForEach(Array(Set(book.labels + item.labels)).sorted(), id: \.self) { name in
                Button {
                    var values = item.labels
                    if values.contains(name) { values.removeAll { $0 == name } } else { values.append(name) }
                    item.labels = values
                } label: {
                    if item.labels.contains(name) { Label(name, systemImage: "checkmark") } else { Text(name) }
                }
            }
            Button("New label", systemImage: "plus") { label = ""; newLabel = true }
        } label: {
            CapsuleTag {
                if item.labels.isEmpty { Label("Labels", systemImage: "tag") }
                else {
                    ForEach(item.labels.prefix(3), id: \.self) { name in
                        Circle().fill(LinearColor.label(name)).frame(width: 8, height: 8)
                    }
                    Text(item.labels.count == 1 ? item.labels[0] : "\(item.labels.count) labels")
                }
            }
        }.accessibilityIdentifier("property.labels")
        Menu {
            Button("No cycle") { item.cycle = nil }
            ForEach((book.cycle - 1)...(book.cycle + 2), id: \.self) { index in
                Button("Cycle \(index)") { item.cycle = index }
            }
        } label: {
            CapsuleTag { Image(systemName: "arrow.triangle.2.circlepath"); Text(item.cycle.map { "Cycle \($0)" } ?? "Cycle") }
        }.accessibilityIdentifier("property.cycle")
        Menu {
            ForEach([0, 1, 2, 3, 5, 8, 13], id: \.self) { points in
                Button(points == 0 ? "No estimate" : "\(points) points") { item.points = points }
            }
        } label: {
            CapsuleTag { Image(systemName: "hexagon"); Text(item.points > 0 ? "\(item.points) pt" : "Estimate") }
        }.accessibilityIdentifier("property.estimate")
        Button { date = item.due ?? Date(); due = true } label: {
            CapsuleTag {
                Image(systemName: "calendar")
                Text(item.due.map { $0.formatted(.dateTime.day().month(.abbreviated)) } ?? "Due date")
            }
        }.accessibilityIdentifier("property.due")
    }
}

struct TagLayout: Layout {
    var gap: CGFloat = 6

    private func frames(width: CGFloat, subviews: Subviews) -> [CGRect] {
        var x: CGFloat = 0, y: CGFloat = 0, height: CGFloat = 0
        return subviews.map { view in
            let natural = view.sizeThatFits(.unspecified)
            let size = CGSize(width: min(width, natural.width), height: natural.height)
            if x > 0 && x + size.width > width { x = 0; y += height + gap; height = 0 }
            let rect = CGRect(origin: .init(x: x, y: y), size: size)
            x += size.width + gap
            height = max(height, size.height)
            return rect
        }
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? 320
        let positions = frames(width: width, subviews: subviews)
        return CGSize(width: width, height: positions.map(\.maxY).max() ?? 0)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let positions = frames(width: bounds.width, subviews: subviews)
        for (view, frame) in zip(subviews, positions) {
            view.place(at: .init(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY),
                       anchor: .topLeading, proposal: ProposedViewSize(frame.size))
        }
    }
}

struct IssueComposer: View {
    @EnvironmentObject private var desk: LinearDesk
    @Environment(\.dismiss) private var dismiss
    @State var draft: LinearIssue
    @State private var photo: PhotosPickerItem?
    @State private var loading = false
    @State private var close = false
    @State private var submitting = false
    @State private var imageError = false
    @FocusState private var editing: Focus?
    private enum Focus { case title, body }
    private var book: LinearWorkspace { desk.workspace }
    private var existing: Bool { book.issue(draft.id) != nil }
    private var valid: Bool { !draft.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    private var changed: Bool {
        if let original = book.issue(draft.id) { return draft != original }
        return valid || !draft.details.isEmpty || !draft.attachments.isEmpty
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 10) {
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        if let parent = book.issue(draft.parent) {
                            Label(parent.code + " · " + parent.title, systemImage: "arrow.turn.down.right")
                                .font(.subheadline).foregroundStyle(.secondary)
                        }
                        TextField("Issue title", text: $draft.title, axis: .vertical)
                            .font(.system(size: 23, weight: .semibold)).focused($editing, equals: .title)
                            .accessibilityIdentifier("issue.title")
                        TextField("Add description…", text: $draft.details, axis: .vertical)
                            .font(.body).lineLimit(4...).focused($editing, equals: .body)
                            .accessibilityIdentifier("issue.description")
                        ForEach(draft.attachments.indices, id: \.self) { i in
                            if let image = UIImage(data: draft.attachments[i]) {
                                Image(uiImage: image).resizable().scaledToFit().frame(maxHeight: 160)
                                    .clipShape(RoundedRectangle(cornerRadius: 10))
                                    .overlay(alignment: .topTrailing) {
                                        Button { draft.attachments.remove(at: i) } label: {
                                            Image(systemName: "xmark.circle.fill").symbolRenderingMode(.palette)
                                                .foregroundStyle(.white, .black.opacity(0.58)).font(.title2)
                                        }.accessibilityLabel("Remove Attachment")
                                    }
                            }
                        }
                        if loading { ProgressView() }
                        if imageError { Text("The image couldn’t be read.").font(.footnote).foregroundStyle(.red) }
                    }.frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 19).padding(.top, 17)
                }.scrollDismissesKeyboard(.interactively)
                IssueProperties(item: $draft, compact: true)
                formatting
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button { if changed { close = true } else { dismiss() } } label: { Image(systemName: "xmark") }
                        .accessibilityLabel("Cancel").accessibilityIdentifier("issue.cancel")
                }
                ToolbarItem(placement: .principal) {
                    Menu {
                        ForEach(book.teams) { team in
                            Button(team.name, systemImage: team.icon) {
                                guard draft.team != team.id else { return }
                                draft.team = team.id
                                if book.project(draft.project)?.team != team.id {
                                    draft.project = nil
                                    draft.milestone = nil
                                }
                            }.accessibilityIdentifier("issue.team." + team.id)
                        }
                    } label: {
                        CapsuleTag {
                            Image(systemName: book.team(draft.team)?.icon ?? "person.2").foregroundStyle(LinearColor.violet)
                            Text(book.team(draft.team)?.name ?? draft.team)
                        }
                    }.accessibilityIdentifier("issue.team")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button {
                        guard !submitting else { return }
                        submitting = true
                        let isNew = !existing
                        if desk.save(draft) {
                            dismiss()
                            if isNew { desk.show(.issue(draft.id)) }
                        } else { submitting = false }
                    } label: { Image(systemName: existing ? "checkmark" : "arrow.up") }
                    .accessibilityLabel(existing ? "Save" : "Create issue").accessibilityIdentifier("issue.submit")
                    .disabled(!valid || loading || submitting)
                }
            }
        }
        .interactiveDismissDisabled(changed)
        .onAppear { if !existing { editing = .title } }
        .confirmationDialog("Close editor?", isPresented: $close, titleVisibility: .visible) {
            if !existing {
                Button("Save draft") {
                    var accepted = false
                    if desk.change({ accepted = $0.storeDraft(draft) }) && accepted { dismiss() }
                }
            }
            Button("Discard changes", role: .destructive) {
                if book.issueDrafts.contains(where: { $0.id == draft.id }) &&
                    !desk.change({ $0.discardDraft(draft.id) }) { return }
                dismiss()
            }
        }
        .task(id: photo) {
            guard let photo else { return }
            loading = true
            defer { loading = false }
            if let data = try? await photo.loadTransferable(type: Data.self), let image = UIImage(data: data) {
                let scale = min(1, 1500 / max(1, image.size.width, image.size.height))
                let size = CGSize(width: max(1, image.size.width * scale), height: max(1, image.size.height * scale))
                let format = UIGraphicsImageRendererFormat()
                format.scale = 1
                let converted = UIGraphicsImageRenderer(size: size, format: format).image { _ in
                    image.draw(in: CGRect(origin: .zero, size: size))
                }
                if let bytes = converted.jpegData(compressionQuality: 0.82) { draft.attachments.append(bytes) }
            } else { imageError = true }
        }
    }

    private var formatting: some View {
        HStack(spacing: 20) {
            PhotosPicker(selection: $photo, matching: .images) { Image(systemName: "photo") }
                .accessibilityLabel("Add image")
            Menu {
                ForEach(book.members) { member in
                    Button(member.name) { draft.details += "@\(member.id) "; editing = .body }
                }
            } label: { Image(systemName: "at") }
            mark("list.bullet", "Bulleted list", "- ")
            mark("checklist", "Task list", "- [ ] ")
            mark("chevron.left.forwardslash.chevron.right", "Code block", "~~~\n\n~~~")
            mark("text.quote", "Quote", "> ")
            Spacer()
            Button { editing = nil } label: { Image(systemName: "keyboard.chevron.compact.down") }
                .accessibilityLabel("Hide Keyboard").accessibilityIdentifier("issue.hideKeyboard")
        }
        .font(.system(size: 16, weight: .medium)).foregroundStyle(.primary)
        .padding(.horizontal, 16).frame(height: 45)
        .background(LinearColor.fill, in: Capsule()).padding(.horizontal, 14).padding(.bottom, 6)
    }

    private func mark(_ icon: String, _ title: String, _ marker: String) -> some View {
        Button {
            if !draft.details.isEmpty && !draft.details.hasSuffix("\n") { draft.details += "\n" }
            draft.details += marker
            editing = .body
        } label: { Image(systemName: icon) }.accessibilityLabel(title)
    }
}
