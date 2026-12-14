import Foundation

extension TaskBook {
    func widgetData(from date: Date, calendar: Calendar = .current) -> ThingsWidgetData {
        let first = calendar.startOfDay(for: date)
        let days = (0...7).compactMap { offset -> ThingsWidgetData.Day? in
            guard let day = calendar.date(byAdding: .day, value: offset, to: first) else { return nil }
            let current = todos.filter { $0.today(day, calendar: calendar) }
            let order = current.filter { !$0.evening } + current.filter(\.evening)
            let rows = order.prefix(4).map { todo in
                ThingsWidgetData.Row(id: todo.id, title: String(todo.title.prefix(90)),
                                     due: todo.due(on: day, calendar: calendar), evening: todo.evening)
            }
            return ThingsWidgetData.Day(date: day, count: current.count,
                                        urgent: current.filter { $0.due(on: day, calendar: calendar) }.count, rows: rows)
        }
        return .init(days: days)
    }

    func linkedTodo(_ id: UUID) -> Todo? {
        todos.first { $0.id == id && $0.deleted == nil }
    }
}
