import SwiftUI

struct WriterSourceDock: View {
    @Binding var edit: WriterSourceEdit
    let host: Manuscript
    let library: WriterLibrary
    let problems: [String]
    var cancel: () -> Void
    var apply: () -> Void
    @FocusState private var focused: Bool
    @State private var heading = ""
    @State private var changingHeading = false
    @State private var path = ""
    @State private var adding = false
    @State private var error: String?
    @State private var discarding = false

    var body: some View {
        VStack(spacing: 0) {
            Divider()
            HStack(spacing: 14) {
                Button("Cancel") {
                    focused = false
                    if edit.changed { discarding = true } else { cancel() }
                }.accessibilityIdentifier("source.cancel")
                Spacer(minLength: 0)
                Text(edit.working.name).font(.subheadline.weight(.medium)).lineLimit(1)
                Spacer(minLength: 0)
                Button {
                    focused = false
                    apply()
                } label: {
                    Text("Apply").bold().frame(minWidth: 52, minHeight: 44).contentShape(Rectangle())
                }
                .disabled(!edit.changed)
                .accessibilityIdentifier("source.apply")
            }
            .font(.subheadline)
            .padding(.horizontal, 16).frame(height: 44)
            if let error {
                Text(error).font(.footnote).foregroundStyle(.red).padding(.horizontal)
            }
            ForEach(Array(problems.prefix(2).enumerated()), id: \.offset) { idx, warning in
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Image(systemName: "exclamationmark.triangle")
                        .foregroundStyle(.orange)
                        .accessibilityHidden(true)
                    Text(verbatim: warning)
                        .lineLimit(2)
                        .accessibilityIdentifier("source.warning.\(idx)")
                }
                .font(.footnote)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 16).padding(.bottom, 4)
            }
            Divider()
            TextEditor(text: Binding(get: { edit.working.text }, set: { edit.update($0) }))
                .id(edit.original.id)
                .focused($focused)
                .font(.system(size: 15, design: .monospaced))
                .autocorrectionDisabled()
                .frame(height: focused ? 85 : 135)
                .accessibilityLabel("Content block source")
                .accessibilityIdentifier("source.editor")
                .padding(.horizontal, 11)
                .background(Color(uiColor: .systemBackground))
            Divider()
            HStack(spacing: 22) {
                Button {
                    focused = false
                    heading = ""
                    changingHeading = true
                } label: { Image(systemName: "textformat.size") }
                    .accessibilityLabel("Change Heading").accessibilityIdentifier("source.heading")
                Menu {
                    Button("Enter a Filename…", systemImage: "text.cursor") {
                        focused = false
                        path = ""
                        adding = true
                    }.accessibilityIdentifier("source.addByName")
                    Button(host.name, systemImage: "doc.text") {
                        append(library.contentPath(host))
                    }.accessibilityIdentifier("source.includeHost")
                    ForEach(library.sorted(library.files.filter {
                        $0.id != edit.original.id && $0.id != host.id && $0.deleted == nil
                    })) { file in
                        Button(library.contentPath(file), systemImage: "doc") {
                            append(library.contentPath(file))
                        }.accessibilityIdentifier("source.insert." + file.name)
                    }
                } label: { Image(systemName: "doc.badge.plus") }
                .accessibilityLabel("Add Content Block").accessibilityIdentifier("source.insert")
                Spacer()
                Button {
                    focused = false
                    edit.undo()
                    error = nil
                } label: { Image(systemName: "arrow.uturn.backward") }
                .disabled(!edit.canUndo)
                .accessibilityLabel("Undo Source Edit").accessibilityIdentifier("source.undo")
                if focused {
                    Button { focused = false } label: { Image(systemName: "keyboard.chevron.compact.down") }
                        .accessibilityLabel("Hide Keyboard")
                }
            }.padding(.horizontal, 17).frame(height: 42)
        }
        .background(.bar)
        .alert("Change Heading", isPresented: $changingHeading) {
            TextField("New heading", text: $heading)
            Button("Update") {
                _ = edit.changeHeading(heading)
                error = nil
            }.disabled(heading.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            Button("Cancel", role: .cancel) {}
        } message: { Text("Replace the first heading in \(edit.working.name), or add one at the top.") }
        .alert("Add Content Block", isPresented: $adding) {
            TextField("Chapter.md", text: $path).autocorrectionDisabled().textInputAutocapitalization(.never)
            Button("Add") { append(path) }.disabled(path.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            Button("Cancel", role: .cancel) {}
        } message: { Text("Enter the name or library path of a Markdown or text document.") }
        .alert("Discard source changes?", isPresented: $discarding) {
            Button("Discard", role: .destructive, action: cancel)
            Button("Keep Editing", role: .cancel) {}
        }
    }

    private func append(_ name: String) {
        focused = false
        error = edit.appendContent(name) ? nil : "Use a local .md, .markdown, .txt or .text filename."
    }
}
