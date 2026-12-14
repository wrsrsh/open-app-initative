import Foundation

@main
struct TaskStateChecks {
    static func main() throws {
        var graph = NoteGraph(name: "Example")
        let project = graph.ensure("Studio")
        let source = graph.ensure("Recordings")
        let assignment = OutlineBlock(text: "Write notes for [[Studio]]")
        graph.update(project) { $0.blocks.append(assignment) }
        graph.update(source) { $0.append(assignment.reference) }
        let id = assignment.id
        precondition(graph.changeTask(id, on: project, to: .open))
        precondition(graph.search { $0.task == .open }.count == 1)
        precondition(graph.resolve(assignment.uid)?.block.checked == false)
        precondition(graph.changeTask(id, on: project, to: .done))
        precondition(!graph.changeTask(id, on: project, to: .done))
        precondition(graph.search { $0.task == .done }.first?.block.id == id)
        precondition(graph.changeTask(id, on: project, to: .canceled))
        precondition(graph.search { $0.checked != nil }.isEmpty)
        precondition(graph.search { $0.task == .canceled }.count == 1)
        precondition(graph.page(project)?.markdown.contains("[-] Write notes for [[Studio]]") == true)
        precondition(graph.resolve(assignment.uid)?.block.body == assignment.body)
        var saved = try JSONDecoder().decode(NoteGraph.self, from: JSONEncoder().encode(graph))
        saved.update(project) { $0.blocks[0].toggle() }
        precondition(saved.resolve(assignment.uid)?.block.task == .open)
        let todo = saved.page(named: "TODO")!
        precondition(saved.rename(todo.id, to: "Ideas"))
        precondition(saved.resolve(assignment.uid)?.block.task == .open)
        precondition(saved.rename(project, to: "Workshop"))
        precondition(saved.resolve(assignment.uid)?.block.body == "Write notes for [[Workshop]]")
        saved.update(project) { $0.trashed = Date() }
        precondition(!saved.changeTask(id, on: project, to: .done))
        precondition(saved.search { $0.task == .open }.isEmpty)
        print("Shared tasks passed: complete, reopen, cancel, links, references, rename, trash and relaunch")
    }
}
