import SwiftUI

extension Project {
    var startLabel: String {
        switch start {
        case .on(let day):
            day.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated).year())
        case .someday: "Someday"
        case nil: "Anytime"
        }
    }
}

struct ProjectSchedule: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var planner: Planner
    let project: Project
    @State private var selected: Date

    init(project: Project) {
        self.project = project
        if case .on(let day) = project.start { _selected = State(initialValue: day) }
        else { _selected = State(initialValue: Date()) }
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Button { save(.on(planner.today)) } label: {
                        Label("Today", systemImage: "star.fill").foregroundStyle(ThingsColor.star)
                    }.accessibilityIdentifier("project.today")
                    Button { save(.on(planner.tomorrow())) } label: {
                        Label("Tomorrow", systemImage: "sunrise.fill").foregroundStyle(.orange)
                    }.accessibilityIdentifier("project.tomorrow")
                    Button { save(.someday) } label: {
                        Label("Someday", systemImage: "archivebox.fill").foregroundStyle(Bucket.someday.tint)
                    }.accessibilityIdentifier("project.someday")
                    if project.start != nil {
                        Button { save(nil) } label: {
                            Label("Clear Start Date", systemImage: "xmark.circle")
                        }.accessibilityIdentifier("project.clear")
                    }
                } header: {
                    Text(project.title)
                } footer: {
                    Text("Until the project starts, look under later projects. Your to-dos keep their own dates.")
                }
                DatePicker("Start date", selection: $selected, displayedComponents: .date)
                    .datePickerStyle(.graphical)
            }
            .navigationTitle("When")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Set") { save(.on(Calendar.current.startOfDay(for: selected))) }
                        .accessibilityIdentifier("project.set")
                }
            }
        }
    }

    private func save(_ start: ProjectStart?) {
        let success = planner.edit { book in
            guard let index = book.projects.firstIndex(where: { $0.id == project.id }) else { return }
            book.projects[index].start = start
        }
        if success { dismiss() }
    }
}

struct ProjectGroup<Row: View>: View {
    @EnvironmentObject private var planner: Planner
    @State private var expanded = false
    let area: UUID?
    var moving = false
    var searching = false
    @ViewBuilder var row: (Project) -> Row

    var body: some View {
        let members = planner.book.projects.filter { $0.area == area }
        let active = members.filter { !$0.isLater(at: planner.today) }
        let later = members.filter { $0.isLater(at: planner.today) }
        ForEach(active) { project in row(project) }
        if !later.isEmpty {
            if !searching {
                let count = later.count == 1 ? "1 later project" : "\(later.count) later projects"
                let prefix = expanded ? "Hide " : (moving ? "Show " : "")
                Button {
                    withAnimation(.snappy) { expanded.toggle() }
                } label: {
                    HStack(spacing: 8) {
                        if !moving {
                            Image(systemName: "circle.circle")
                                .font(.system(size: 21)).frame(width: 25)
                        }
                        Text(prefix + count)
                        Spacer()
                    }.foregroundStyle(.secondary).frame(minHeight: 44).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier((moving ? "move.later." : "home.later.") + (area?.uuidString ?? "main"))
                .accessibilityValue(expanded ? "Expanded" : "Collapsed")
            }
            if searching || expanded {
                ForEach(later) { project in
                    row(project).opacity(0.82)
                }
            }
        }
    }
}
