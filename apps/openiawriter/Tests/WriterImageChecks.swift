import Foundation

@main enum WriterImageChecks {
    static func main() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let disk = WriterDisk(url: root.appendingPathComponent("working/library.json"))
        let other = WriterDisk(url: root.appendingPathComponent("second/library.json"))
        let folder = WriterImageFolder(disk: disk)
        let second = WriterImageFolder(disk: other)
        let empty = try folder.images()
        precondition(empty.isEmpty)
        // Exercise the store's framing, isolation and overwrite policy here.
        // Real decoding and PDF rendering are exercised by the iOS UI suite.
        let bytes = Data([0xff, 0xd8, 0xff, 0xe0, 0x00, 0x02, 0xff, 0xd9])
        let saved = try folder.saveJPEG(bytes, named: "../../Dawn 🌄.heic")
        let again = try folder.saveJPEG(bytes, named: "Dawn.png")
        precondition(saved.name == "Dawn.jpg")
        precondition(again.name == "Dawn 2.jpg")
        precondition((try? folder.images()) == [saved, again])
        precondition((try? Data(contentsOf: folder.file(saved))) == bytes)
        precondition((try? second.file(saved)) == nil)
        precondition((try? folder.saveJPEG(Data("not a picture".utf8), named: "fail.jpeg")) == nil)
        let link = folder.directory.appendingPathComponent("Other.jpg")
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: folder.file(saved))
        precondition((try? folder.file(WriterImageReference(name: "Other.jpg")!)) == nil)
        precondition((try? folder.images()) == [saved, again])
        let blocked = WriterDisk(url: root.appendingPathComponent("bad/library.json"))
        let alias = WriterImageFolder(disk: blocked)
        try FileManager.default.createDirectory(at: alias.directory.deletingLastPathComponent(), withIntermediateDirectories: true)
        try FileManager.default.createSymbolicLink(at: alias.directory, withDestinationURL: folder.directory)
        precondition((try? alias.saveJPEG(bytes, named: "Secret")) == nil)

        let image = WriterImageReference(name: "Dawn 2.jpg", caption: "First [light]\nby the lake")!
        precondition(image.source == "![First (light) by the lake](Images/Dawn%202.jpg)")
        precondition(WriterImageReference(line: image.source) == image)
        precondition(WriterImageReference(line: "Dawn.jpg") == saved)
        precondition(WriterImageReference(line: "Images/Dawn.jpg") == saved)
        precondition(WriterImageReference(line: "/Images/Dawn.jpg") == saved)
        for path in ["../Dawn.jpg", "file:///Images/Dawn.jpg", "Images/../../Dawn.jpg",
                     "![alt](https://example.org/dawn.jpg)", "![alt](Images/..%2FDawn.jpg)",
                     "![alt](Images/%252e%252e%252fsecret.jpg)", "/tmp/Dawn.jpg", "Images/Dawn.jpg?x=1",
                     "bad.png\0", "a\\b.png", "Dawn.txt", "![bad](", "![bad](x.png/)", "Images/.private.jpg"] {
            precondition(WriterImageReference(line: path) == nil, path)
        }
        let text = "🎨 Dawn\n\nFog lifted."
        let range = NSRange(location: 3, length: 4)
        let edit = image.edit(in: text, selection: range)!
        let changed = edit.applying(to: text)!
        precondition(changed == "🎨 Dawn\n\n" + image.source + "\n\nFog lifted.")
        precondition(edit.inverse.applying(to: changed) == text)
        precondition(image.edit(in: text, selection: NSRange(location: 1, length: 0)) == nil)
        let emptyEdit = saved.edit(in: "", selection: NSRange(location: 0, length: 0))!
        precondition(emptyEdit.applying(to: "") == "Images/Dawn.jpg\n\n")
        let sections = Markdown.blocks(changed)
        precondition(sections.count == 3 && WriterImageReference(line: sections[1].value) == image)
        print("Local image references, duplicate names, UTF-16 insertion, undo and isolated folders passed")
    }
}
