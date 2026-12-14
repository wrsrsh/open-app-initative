import Foundation

@main
enum CollectionOrderChecks {
    static func main() {
        let all = ["A", "Hidden", "B", "C", "Private"]
        let visible = ["A", "B", "C"]
        precondition(CollectionOrder.moving("B", to: 0, visible: visible, all: all) == ["B", "Hidden", "A", "C", "Private"])
        precondition(CollectionOrder.moving("A", to: 2, visible: visible, all: all) == ["B", "Hidden", "C", "A", "Private"])
        precondition(CollectionOrder.moving("Hidden", to: 0, visible: visible, all: all) == all)
        precondition(CollectionOrder.moving("B", to: -1, visible: visible, all: all) == all)
        precondition(CollectionOrder.moving("B", to: 3, visible: visible, all: all) == all)
        precondition(CollectionOrder.moving("B", to: 2, visible: ["B", "B", "C"], all: all) == all)
        precondition(CollectionOrder.moving("B", to: 2, visible: ["C", "B", "A"], all: all) == all)
        for n in 1...30 {
            let order = (0..<n).map(String.init)
            let choices = order.filter { Int($0)! % 4 != 3 }
            for item in choices {
                for index in choices.indices {
                    let next = CollectionOrder.moving(item, to: index, visible: choices, all: order)
                    precondition(next.count == n && Set(next) == Set(order))
                    precondition(next.filter { choices.contains($0) }[index] == item)
                    for i in order.indices where !choices.contains(order[i]) { precondition(next[i] == order[i]) }
                }
            }
        }
        print("Collection order checks passed")
    }
}
