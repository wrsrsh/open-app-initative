import SwiftUI
import UniformTypeIdentifiers

struct BoardExport: View {
    let library: MuseLibrary
    @State private var pdf = true
    @State private var file: URL?
    @State private var error: String?
    private var board: MuseBoard { library.board }
    private var contentSize: CGSize {
        let rect = board.bounds.insetBy(dx:-21,dy:-12)
        let factor = min(2.3,3550/max(rect.width,rect.height))
        return CGSize(width:max(1,rect.width*factor),height:max(1,rect.height*factor))
    }

    var body: some View {
        NavigationStack {
            VStack(spacing:20) {
                BoardSnapshot(library:library,board:board)
                    .background(Color.museCanvas(library.workspace.dark))
                    .aspectRatio(contentSize,contentMode:.fit).shadow(radius:5)
                    .frame(maxWidth:.infinity,maxHeight:.infinity)
                Text(library.displayTitle).font(.headline)
                Picker("Export format",selection:$pdf) {
                    Text("PDF").tag(true)
                    Text("PNG").tag(false)
                }.pickerStyle(.segmented)
                if let file {
                    ShareLink(item:file) {
                        Label("Share \(pdf ? "PDF" : "PNG")",systemImage:"square.and.arrow.up")
                            .frame(maxWidth:.infinity).padding(.vertical,5)
                    }.buttonStyle(.borderedProminent).accessibilityIdentifier("board-share")
                } else if let error { Text(error).foregroundStyle(.red) }
                else { ProgressView() }
            }.padding(18)
            .navigationTitle("Export board").navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Done") { library.sheet = nil }.accessibilityIdentifier("board-export-done") }
            .task(id:pdf) { export() }
            .onDisappear { clean() }
        }
    }

    @MainActor private func export() {
        clean()
        error = nil
        let size = contentSize
        let preview = BoardSnapshot(library:library,board:board)
            .frame(width:size.width,height:size.height)
            .background(Color.museCanvas(library.workspace.dark))
            .environment(\.colorScheme,library.workspace.dark ? .dark : .light)
        let renderer = ImageRenderer(content:preview)
        guard let image = renderer.uiImage else { error = "This board couldn’t be rendered."; return }
        let directory = URL.temporaryDirectory.appendingPathComponent(UUID().uuidString,isDirectory:true)
        let name = library.displayTitle.replacingOccurrences(of:"/",with:"-")
        let address = directory.appendingPathComponent(String(name.prefix(76))+(pdf ? ".pdf" : ".png"))
        do {
            try FileManager.default.createDirectory(at:directory,withIntermediateDirectories:true)
            if pdf {
                let page = CGRect(x:0,y:0,width:size.width/2,height:size.height/2)
                try UIGraphicsPDFRenderer(bounds:page).writePDF(to:address) { context in
                    context.beginPage()
                    image.draw(in:page)
                }
            } else {
                guard let data = image.pngData() else { throw CocoaError(.fileWriteUnknown) }
                try data.write(to:address,options:.atomic)
            }
            file = address
        } catch { self.error = error.localizedDescription }
    }

    private func clean() {
        if let file { try? FileManager.default.removeItem(at:file.deletingLastPathComponent()) }
        file = nil
    }
}
