import Foundation

@main
struct WriterExchangeChecks {
    static func main() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let disk = WriterDisk(url: root.appendingPathComponent("library.json"))
        let exchange = try WriterExchange.make(disk: disk, sample: true)
        var source = try exchange.items()
        precondition(source.count == 1)
        let initial = try WriterExchange.read(source[0].url)
        precondition(initial.name == WriterExchange.sampleName && initial.text == WriterExchange.sample)
        let edited = initial.text + "\n\nAn afternoon in Málaga. 🌇"
        let result = try exchange.save(name: initial.name, text: edited)
        precondition(result.lastPathComponent == "Café 2.md")
        let bytes = try Data(contentsOf: result)
        precondition(bytes == Data(edited.utf8))
        let unchanged = try WriterExchange.read(source[0].url)
        precondition(unchanged.text == initial.text)
        let escaped = try exchange.save(name: "../../unexpected", text: "Local")
        precondition(escaped.deletingLastPathComponent().standardizedFileURL == exchange.folder.standardizedFileURL)
        let invalid = root.appendingPathComponent("invalid.md")
        try Data([255, 0]).write(to: invalid)
        do { _ = try WriterExchange.read(invalid); preconditionFailure() }
        catch WriterExchange.Issue.notText {}
        let alias = exchange.folder.appendingPathComponent("Link.md")
        try FileManager.default.createSymbolicLink(at: alias, withDestinationURL: invalid)
        source = try exchange.items()
        precondition(!source.contains { $0.name == alias.lastPathComponent })
        do { _ = try WriterExchange.read(alias); preconditionFailure() }
        catch WriterExchange.Issue.unavailable {}
        let conflict = try exchange.save(name: "Link.md", text: "New file")
        let original = try Data(contentsOf: invalid)
        precondition(conflict.lastPathComponent == "Link 2.md" && original == Data([255, 0]))
        let same = try WriterExchange.make(disk: disk, sample: true)
        let copies = try same.items()
        precondition(copies.count == 4)
        var library = WriterLibrary()
        let a = library.add(initial.name, text: initial.text)
        let copy = try WriterExchange.read(result)
        let b = library.add(copy.name, text: copy.text)
        precondition(a != b && library.file(a)?.text == initial.text && library.file(b)?.text == edited)
        print("Writer Files exchange passed: full UTF-8, unique names, reload, collision and invalid file handling")
    }
}
