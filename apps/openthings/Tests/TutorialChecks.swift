import Foundation

@main
struct TutorialChecks {
    static func main() throws {
        var book = TaskBook()
        let personal = Todo(title: "Remember the umbrella")
        book.save(personal)
        book.addTutorial()
        let first = book
        precondition(book.projects.count == 1 && book.todos.count == 7)
        book.addTutorial()
        precondition(first == book)
        book.projects[0].title = "My first list"
        book.complete(book.todos[1].id)
        let changed = book
        var reopened = try JSONDecoder().decode(TaskBook.self, from: JSONEncoder().encode(book))
        reopened.addTutorial()
        precondition(reopened == changed)
        precondition(reopened.tutorial?.title == "My first list")
        precondition(reopened.items(.smart(.inbox)) == [personal])
        let original = Project(title: "Meet Things for iPhone")
        var previousVersion = TaskBook(projects: [original])
        previousVersion.addTutorial()
        precondition(previousVersion.projects == [original])
        print("Tutorial replay passed with edited projects, completed lessons, existing tasks and legacy titles")
    }
}
