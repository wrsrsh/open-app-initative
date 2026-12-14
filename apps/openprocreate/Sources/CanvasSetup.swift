import SwiftUI

struct CanvasPresets: View {
    let templates: [CanvasTemplate]
    var onMake: (Artwork) -> Void
    var onCustom: (CanvasTemplate) -> Void
    var onDelete: (UUID) -> Void
    @State private var deleting: CanvasTemplate?
    private let options = [
        ("Square",2048,2048),("Portrait",1200,1600),("Landscape",1920,1080),
        ("A4",2480,3508),("Postcard",1800,1200),("Story",1080,1920)
    ]

    var body: some View {
        VStack(spacing:0) {
            HStack {
                Text("New canvas").font(.title3.bold())
                Spacer()
                Button { onCustom(CanvasTemplate()) } label: {
                    Image(systemName:"rectangle.badge.plus").font(.title3).frame(width:38,height:38)
                }.accessibilityLabel("Custom canvas").accessibilityIdentifier("canvas-custom")
            }
            .padding(.horizontal,17).frame(height:58)
            Divider()
            ScrollView {
                LazyVStack(spacing:0) {
                    ForEach(templates) { template in
                        HStack(spacing:0) {
                            preset(template.name,template.width,template.height) { onMake(template.artwork()) }
                            Menu {
                                Button("Edit",systemImage:"pencil") { onCustom(template) }
                                Button("Delete",systemImage:"trash",role:.destructive) { deleting = template }
                            } label: { Image(systemName:"ellipsis.circle").frame(width:36,height:46) }
                            .tint(Color.secondary).padding(.trailing,6)
                            .accessibilityLabel("Edit or delete preset")
                            .accessibilityIdentifier("preset-more-"+template.name)
                        }
                        Divider()
                    }
                    ForEach(options,id:\.0) { option in
                        preset(option.0,option.1,option.2) {
                            onMake(Artwork("Untitled Artwork",width:option.1,height:option.2))
                        }
                        Divider()
                    }
                }
            }
            .frame(height:templates.isEmpty ? 330 : 385)
        }
        .frame(width:310)
        .preferredColorScheme(.dark)
        .alert("Delete preset?",isPresented:Binding(get:{ deleting != nil },set:{ if !$0 { deleting = nil } }),
               presenting:deleting) { entry in
            Button("Delete",role:.destructive) { onDelete(entry.id) }
            Button("Cancel",role:.cancel) {}
        } message: { entry in
            Text("Your artwork will stay in the gallery. Only the “\(entry.name)” preset will be removed.")
        }
    }

    private func preset(_ name: String, _ width: Int, _ height: Int, make: @escaping () -> Void) -> some View {
        Button(action:make) {
            HStack(spacing:11) {
                RoundedRectangle(cornerRadius:2).stroke(.secondary,lineWidth:1.4)
                    .aspectRatio(CGFloat(width)/CGFloat(height),contentMode:.fit).frame(width:24,height:24)
                Text(name).font(.body.weight(.medium)).lineLimit(1)
                Spacer(minLength:0)
                Text(String(width)+" × "+String(height)+"px")
                    .font(.caption).foregroundStyle(.secondary).lineLimit(1).fixedSize()
            }
            .padding(.leading,17).padding(.trailing,11).frame(height:54).contentShape(Rectangle())
        }
        .buttonStyle(.plain).accessibilityIdentifier("preset-"+name)
    }
}

struct CustomCanvas: View {
    private enum Field: Hashable { case name, width, height, dpi }
    private let original: CanvasTemplate
    private let editing: Bool
    private let commit: (CanvasTemplate, Bool) -> Void
    @State private var draft: CanvasDraft
    @State private var savePreset = false
    @FocusState private var field: Field?
    @Environment(\.dismiss) private var dismiss

    init(_ source: CanvasTemplate, editing: Bool, commit: @escaping (CanvasTemplate, Bool) -> Void) {
        original = source
        self.editing = editing
        self.commit = commit
        _draft = State(initialValue:CanvasDraft(source))
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack {
                        canvasShape
                        VStack(alignment:.leading,spacing:4) {
                            TextField("Untitled Artwork",text:$draft.title)
                                .font(.headline).focused($field,equals:.name)
                                .accessibilityIdentifier("canvas-title")
                            if let template = draft.template {
                                Text(template.dimensions).font(.footnote.monospacedDigit()).foregroundStyle(.secondary)
                                    .accessibilityIdentifier("canvas-dimensions")
                            } else {
                                Text("Check dimensions").font(.footnote).foregroundStyle(.orange)
                            }
                        }.padding(.leading,8)
                        Spacer(minLength:0)
                        Button { draft.rotate() } label: {
                            Image(systemName:"rotate.right").frame(width:36,height:40)
                        }
                        .buttonStyle(.borderless).accessibilityLabel("Switch width and height")
                        .accessibilityIdentifier("canvas-rotate")
                    }
                    .padding(.vertical,6)
                    .accessibilityElement(children: .contain)
                }
                Section {
                    Picker("Units",selection:Binding(get:{draft.unit},set:{ next in
                        field = nil
                        draft.convert(to:next)
                    })) {
                        ForEach(CanvasUnit.allCases,id:\.self) { unit in
                            Text(unit.rawValue).tag(unit)
                        }
                    }
                    .pickerStyle(.segmented).disabled(draft.template == nil)
                    dimension("Width",.width,$draft.width)
                    dimension("Height",.height,$draft.height)
                    dimension("DPI",.dpi,$draft.dpi)
                    if let template = draft.template {
                        LabeledContent("Maximum layers",value:String(template.artwork().layerLimit))
                    }
                } header: {
                    HStack {
                        Text("Dimensions")
                        Spacer()
                        Button("Reset") {
                            field = nil
                            let name = draft.title, transparent = draft.transparent
                            draft = CanvasDraft(original)
                            draft.title = name
                            draft.transparent = transparent
                        }
                        .textCase(nil).accessibilityIdentifier("canvas-reset")
                    }
                } footer: {
                    if let error = draft.error {
                        Text(error).foregroundStyle(.orange).accessibilityIdentifier("canvas-limit")
                    }
                }
                Section {
                    Toggle("Transparent background",isOn:$draft.transparent).accessibilityIdentifier("canvas-transparent")
                    if !editing {
                        Toggle("Save as preset",isOn:$savePreset).accessibilityIdentifier("canvas-save-preset")
                    }
                }
            }
            .scrollDismissesKeyboard(.immediately)
            .navigationTitle(editing ? "Edit preset" : "Custom canvas")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement:.cancellationAction) {
                    Button("Cancel") { dismiss() }.accessibilityIdentifier("canvas-cancel")
                }
                ToolbarItem(placement:.confirmationAction) {
                    Button(editing ? "Save" : "Create") {
                        guard let template = draft.template else { return }
                        commit(template,savePreset)
                    }.disabled(draft.template == nil).accessibilityIdentifier("canvas-create")
                }
                ToolbarItemGroup(placement:.keyboard) {
                    Spacer()
                    Button("Done") { field = nil }.accessibilityIdentifier("canvas-done")
                }
            }
        }
    }

    private func dimension(_ label: String, _ target: Field, _ value: Binding<String>) -> some View {
        let code = "canvas-" + label.lowercased()
        let decimal = target != .dpi && draft.unit != .pixels
        return HStack(spacing: 6) {
            Text(label)
            Spacer(minLength: 4)
            TextField("0", text: value)
                .keyboardType(decimal ? .decimalPad : .numberPad)
                .focused($field, equals: target)
                .multilineTextAlignment(.trailing)
                .monospacedDigit().frame(maxWidth: 148, minHeight: 40)
                .accessibilityLabel(label).accessibilityIdentifier(code)
            Text(target == .dpi ? "dpi" : draft.unit.rawValue)
                .font(.footnote).foregroundStyle(.secondary).frame(width: 28)
            Button {
                value.wrappedValue = ""
                field = target
            } label: {
                Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
                    .frame(width: 38, height: 40).contentShape(Rectangle())
            }
            .buttonStyle(.borderless).disabled(value.wrappedValue.isEmpty)
            .accessibilityLabel("Clear " + label)
            .accessibilityIdentifier(code + "-clear")
        }
        .accessibilityElement(children: .contain)
    }

    private var canvasShape: some View {
        let template = draft.template ?? original
        let maxSide = CGFloat(max(template.width,template.height))
        return RoundedRectangle(cornerRadius:3)
            .fill(draft.transparent ? Color.clear : .white)
            .overlay(RoundedRectangle(cornerRadius:3).stroke(.secondary,style:StrokeStyle(lineWidth:1,dash:draft.transparent ? [3,2] : [])))
            .frame(width:max(2,48*CGFloat(template.width)/maxSide),height:max(2,48*CGFloat(template.height)/maxSide))
            .frame(width:50,height:50)
            .accessibilityHidden(true)
    }
}
