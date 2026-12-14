import Foundation

@main enum ArtifactCopyChecks {
    static func main() throws {
        let manager = FileManager.default
        let root = manager.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        defer { try? manager.removeItem(at: root) }
        let first = ChatDisk(url: root.appendingPathComponent("First/library.json"))
        let second = ChatDisk(url: root.appendingPathComponent("Second/library.json"))
        let original = "print(\"café\")\n\n    # whitespace 🪴\n"
        let one = try first.saveCopy(title: "List · python", text: original)
        let two = try first.saveCopy(title: "List · python", text: "v2")
        precondition(one == "List python.py" && two == "List python 2.py")
        let another = try first.saveCopy(title: "../some:other\\dir/ Résumé", text: "### Revised")
        precondition(another == "some other dir Résumé.md")
        let reread = try ChatDisk(url: first.url).readCopy(one)
        precondition(original == reread)
        let copies = try first.listCopies()
        precondition(copies.count == 3)
        precondition(copies.first(where: { $0.name == one })?.bytes == original.utf8.count)
        let other = try second.listCopies()
        precondition(other.isEmpty)
        do { _ = try second.readCopy(one); preconditionFailure() } catch {}
        do { _ = try first.readCopy("../library.json"); preconditionFailure() } catch {}
        do { _ = try first.saveCopy(title: "Empty", text: " \n"); preconditionFailure() } catch {}
        let bogus = root.appendingPathComponent("First/Exports/unsafe.md")
        try manager.createSymbolicLink(at: bogus, withDestinationURL: root.appendingPathComponent("First/Exports/" + one))
        do { _ = try first.readCopy("unsafe.md"); preconditionFailure() } catch {}
        do { try first.deleteCopy("unsafe.md"); preconditionFailure() } catch {}
        let list = try first.listCopies()
        precondition(list.count == 3)
        try first.deleteCopy(two)
        let left = try first.listCopies()
        precondition(left.count == 2 && left.contains { $0.name == one })
        print("Artifact export checks passed")
    }
}
