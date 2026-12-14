import SwiftUI

/// The sheet retains the starting board while the user compares destinations.
/// Dismissing any step leaves both boards and the previous undo untouched.
struct BoardOrganizer: View {
    let desk: DiscoveryDesk
    let source: IdeaBoard
    let category: UUID?
    @Environment(\.dismiss) private var dismiss
    @State private var selected: Set<String> = []
    @State private var step = Step.selection
    @State private var issue: String?

    private enum Step {
        case selection
        case boards(BoardTransfer.Kind)
        case sections(BoardTransfer.Kind, IdeaBoard)
        case review(BoardTransfer)

        var title: String {
            switch self {
            case .selection: "Organize"
            case .boards(let kind): kind.rawValue + " to board"
            case .sections(_, let board): board.title
            case .review(let plan): plan.kind == .move ? "Review move" : "Review copy"
            }
        }

        var isFirst: Bool {
            if case .selection = self { return true }
            return false
        }
    }

    private var visible: [String] {
        source.items.filter { category == nil || $0.section == category }.map(\.id)
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                if let issue {
                    Text(issue).font(.subheadline).foregroundStyle(Color.pinRed)
                        .padding().accessibilityIdentifier("organize-error")
                }
                switch step {
                case .selection: selection
                case .boards(let kind): destinations(kind)
                case .sections(let kind, let board): sections(kind, board)
                case .review(let plan):
                    BoardTransferPreview(desk: desk, plan: plan) { accepted in
                        commit(plan, privacyAccepted: accepted)
                    }
                }
            }
            .navigationTitle(step.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button(action: back) {
                        Image(systemName: step.isFirst ? "xmark" : "chevron.backward")
                    }
                    .accessibilityLabel(step.isFirst ? "Close" : "Back")
                    .accessibilityIdentifier("organize-back")
                }
                if !step.isFirst {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("Cancel") { dismiss() }.accessibilityIdentifier("organize-cancel")
                    }
                }
            }
        }
        .presentationDetents([.large])
    }

    private var selection: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(source.title).font(.title2.bold())
                        if let section = source.sections.first(where: { $0.id == category }) {
                            Text(section.name).font(.subheadline).foregroundStyle(.secondary)
                        }
                    }
                    HStack {
                        Text("\(selected.count) selected").font(.headline.monospacedDigit())
                            .accessibilityIdentifier("organize-count")
                        Spacer()
                        Button(selected.count == visible.count ? "Clear all" : "Select all") {
                            selected = selected.count == visible.count ? [] : Set(visible)
                        }
                        .buttonStyle(PinCapsuleStyle(height: 44))
                        .accessibilityIdentifier("organize-all")
                    }
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 105), spacing: 7)], spacing: 7) {
                        ForEach(visible, id: \.self) { id in
                            if let pin = desk.pin(id) { tile(pin) }
                        }
                    }
                }.padding(16)
            }
            HStack(spacing: 10) {
                Button("Copy") { step = .boards(.copy) }
                    .buttonStyle(PinCapsuleStyle(full: true)).accessibilityIdentifier("organize-copy")
                Button("Move") { step = .boards(.move) }
                    .buttonStyle(PinCapsuleStyle(ink: .white, color: .pinRed, full: true))
                    .accessibilityIdentifier("organize-move")
            }
            .disabled(selected.isEmpty)
            .padding(16)
        }
    }

    private func tile(_ pin: PhotoIdea) -> some View {
        let chosen = selected.contains(pin.id)
        return Button {
            if !selected.insert(pin.id).inserted { selected.remove(pin.id) }
        } label: {
            PinPicture(desk: desk, pin: pin)
                .aspectRatio(0.82, contentMode: .fit)
                .overlay { Color.black.opacity(chosen ? 0.18 : 0) }
                .clipShape(.rect(cornerRadius: 16))
                .overlay {
                    RoundedRectangle(cornerRadius: 16)
                        .strokeBorder(chosen ? Color.pinRed : .clear, lineWidth: 3)
                }
                .overlay(alignment: .topTrailing) {
                    Image(systemName: chosen ? "checkmark.circle.fill" : "circle")
                        .font(.system(size: 25, weight: .bold))
                        .foregroundStyle(.white, Color.pinRed)
                        .background(.black.opacity(0.3), in: Circle())
                        .padding(8)
                }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(pin.title)
        .accessibilityAddTraits(chosen ? .isSelected : [])
        .accessibilityIdentifier("organize-item-" + pin.id)
    }

    private func destinations(_ kind: BoardTransfer.Kind) -> some View {
        let options = desk.boards.filter { board in
            board.id != source.id || (kind == .move && !board.sections.isEmpty)
        }
        return ScrollView {
            LazyVStack(alignment: .leading, spacing: 15) {
                Text("\(selected.count) selected from \(source.title)")
                    .font(.headline).accessibilityIdentifier("organize-source")
                if options.isEmpty {
                    ContentUnavailableView("No destination yet", systemImage: "square.grid.2x2",
                                           description: Text(kind == .copy ? "Create another board before copying pins." : "Create a board or add a section before moving pins."))
                }
                ForEach(options) { board in
                    Button {
                        if board.sections.isEmpty { review(kind, board, section: nil) }
                        else { step = .sections(kind, board) }
                    } label: {
                        HStack(spacing: 12) {
                            BoardPhoto(desk: desk, board: board, combined: true)
                                .frame(width: 82, height: 70).clipShape(.rect(cornerRadius: 14))
                            VStack(alignment: .leading, spacing: 5) {
                                HStack(spacing: 5) {
                                    if board.secret { Image(systemName: "lock.fill").font(.subheadline) }
                                    Text(board.title).font(.headline)
                                }
                                Text(board.id == source.id ? "Change section" : "\(board.items.count) pins")
                                    .font(.subheadline).foregroundStyle(.secondary)
                            }
                            Spacer()
                            Image(systemName: "chevron.forward").font(.subheadline.bold())
                        }.contentShape(Rectangle())
                    }
                    .accessibilityIdentifier("organize-board-" + board.title)
                }
            }.buttonStyle(.plain).padding(16)
        }
    }

    private func sections(_ kind: BoardTransfer.Kind, _ board: IdeaBoard) -> some View {
        List {
            Section("Choose a section") {
                Button { review(kind, board, section: nil) } label: {
                    Label("No section", systemImage: "square.grid.2x2")
                }.accessibilityIdentifier("organize-unfiled")
                ForEach(board.sections) { section in
                    Button { review(kind, board, section: section.id) } label: {
                        Label(section.name, systemImage: "folder")
                    }.accessibilityIdentifier("organize-section-" + section.name)
                }
            }
        }
    }

    private func review(_ kind: BoardTransfer.Kind, _ board: IdeaBoard, section: UUID?) {
        do {
            step = .review(try BoardTransfer(kind, from: source, to: board, section: section, selected: selected))
        } catch { issue = error.localizedDescription }
    }

    private func back() {
        issue = nil
        switch step {
        case .selection: dismiss()
        case .boards: step = .selection
        case .sections(let kind, _): step = .boards(kind)
        case .review(let plan):
            step = plan.destination.sections.isEmpty
                ? .boards(plan.kind) : .sections(plan.kind, plan.destination)
        }
    }

    private func commit(_ plan: BoardTransfer, privacyAccepted: Bool) {
        do {
            try desk.editBoards(plan.message) {
                try plan.apply(to: &$0, privacyAccepted: privacyAccepted)
            }
            dismiss()
        } catch { issue = error.localizedDescription }
    }
}

private struct BoardTransferPreview: View {
    let desk: DiscoveryDesk
    let plan: BoardTransfer
    let apply: (Bool) -> Void
    @State private var privacyAccepted = false

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 17) {
                    if plan.sameBoard {
                        board(plan.destination, total: plan.destinationCount, id: "destination")
                    } else {
                        board(plan.source, total: plan.sourceCount, id: "origin")
                        board(plan.destination, total: plan.destinationCount, id: "destination")
                    }
                    summary
                    if plan.needsReview { privacy }
                    if !plan.additions.isEmpty {
                        thumbnails(plan.additions, title: plan.sameBoard ? "Changing section" : "New to this board")
                    }
                    if plan.unchanged > 0 {
                        let changing = Set(plan.additions)
                        thumbnails(plan.selected.filter { !changing.contains($0) },
                                   title: plan.sameBoard ? "Already in place" : "Already on this board")
                    }
                }.padding(16)
            }
            Button(plan.changed == 0 ? "No changes" : plan.action) { apply(privacyAccepted) }
                .buttonStyle(PinCapsuleStyle(ink: .white, color: .pinRed, full: true))
                .disabled(plan.changed == 0 || (plan.needsReview && !privacyAccepted))
                .accessibilityIdentifier("organize-confirm")
                .padding(16)
        }
    }

    private func board(_ board: IdeaBoard, total: Int, id: String) -> some View {
        HStack(spacing: 12) {
            BoardPhoto(desk: desk, board: board, combined: true)
                .frame(width: 76, height: 65).clipShape(.rect(cornerRadius: 14))
            VStack(alignment: .leading, spacing: 4) {
                Text(id == "origin" ? "From" : "To").font(.caption.bold()).foregroundStyle(.secondary)
                HStack(spacing: 5) {
                    if board.secret { Image(systemName: "lock.fill").font(.subheadline) }
                    Text(board.title).font(.headline)
                }
                if id == "destination" && !board.sections.isEmpty {
                    Text(plan.section?.name ?? "No section").font(.subheadline)
                        .accessibilityIdentifier("organize-section-name")
                }
                Text("\(board.items.count) → \(total) pins")
                    .font(.subheadline.monospacedDigit()).foregroundStyle(.secondary)
                    .accessibilityLabel("\(board.items.count) now, \(total) after")
                    .accessibilityIdentifier("organize-" + id + "-count")
            }
            Spacer(minLength: 0)
        }
    }

    private var summary: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(plan.sameBoard ? "\(plan.additions.count) changing section" : "\(plan.additions.count) new to this board")
                .font(.headline).accessibilityIdentifier("organize-new")
            if plan.unchanged > 0 {
                Text(plan.sameBoard ? "\(plan.unchanged) already in place" : "\(plan.unchanged) already saved")
                    .font(.subheadline.weight(.semibold)).accessibilityIdentifier("organize-existing")
            }
            if plan.sameBoard {
                Text("Pins keep their order and saved dates.")
            } else {
                if plan.unchanged > 0 { Text("Pins already here keep their original sections.") }
                Text(plan.removesOriginals
                     ? "All selected pins will leave \(plan.source.title)."
                     : "The originals stay in \(plan.source.title).")
            }
        }
        .font(.subheadline)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(Color.pinGray, in: .rect(cornerRadius: 16))
    }

    private var privacy: some View {
        Button {
            privacyAccepted.toggle()
        } label: {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: privacyAccepted ? "checkmark.square.fill" : "square")
                    .font(.title2)
                VStack(alignment: .leading, spacing: 6) {
                    Text("Allow pins on a board that isn’t secret").font(.headline)
                    Text("\(plan.destination.title) isn’t marked Secret. Your boards stay on this device.")
                        .font(.subheadline).foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
            }
            .multilineTextAlignment(.leading)
            .padding(14)
            .overlay { RoundedRectangle(cornerRadius: 16).strokeBorder(Color.pinText, lineWidth: 1.5) }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityValue(privacyAccepted ? "Checked" : "Unchecked")
        .accessibilityIdentifier("organize-privacy")
    }

    private func thumbnails(_ pins: [String], title: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(.subheadline.weight(.semibold))
            ScrollView(.horizontal) {
                LazyHStack(spacing: 6) {
                    ForEach(pins, id: \.self) { id in
                        if let pin = desk.pin(id) {
                            PinPicture(desk: desk, pin: pin).frame(width: 79, height: 88)
                                .clipShape(.rect(cornerRadius: 12))
                        }
                    }
                }
            }.scrollIndicators(.hidden)
        }
    }
}
