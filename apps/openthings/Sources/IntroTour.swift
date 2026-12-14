import SwiftUI

extension TaskBook {
    mutating func addTutorial() {
        guard !projects.contains(where: { $0.title == "Meet Things for iPhone" }) else { return }
        let project = Project(title: "Meet Things for iPhone")
        projects.insert(project, at: 0)
        let lessons = [
            ("Tap this to-do", "You’re looking at a to-do. Use the checkbox to finish it, then find it in the Logbook."),
            ("Create your first to-do", "Tap the blue plus button, give the new to-do a name, and save it."),
            ("Put this to-do in Today", "Swipe to the right and choose Today. A star marks your plan for the day."),
            ("Make a checklist", "Open the checklist control below to break a task down into smaller steps."),
            ("Organize related work", "Tap the project menu and choose New Heading to group to-dos."),
            ("Find anything", "Pull down on a list to search for tasks, tags, and projects.")
        ]
        for entry in lessons { save(Todo(title: entry.0, notes: entry.1, project: project.id, inbox: false)) }
    }

    static func practice() -> Self {
        let now = Calendar.current.startOfDay(for: Date())
        let family = Area(title: "Family", collapsed: true)
        let work = Area(title: "Work", collapsed: true)
        let money = Area(title: "Money matters", collapsed: true)
        let meeting = Project(title: "Project 101")
        var book = TaskBook(areas: [family, work, money], projects: [meeting])
        book.save(Todo(title: "Feed the cat", checks: [.init(text: "Fill the water bowl")], tags: ["Home"],
                       inbox: false, start: now, evening: true, deadline: now))
        book.save(Todo(title: "Meeting with John", checks: [.init(text: "Review the agenda")], tags: ["Projects"],
                       project: meeting.id, inbox: false, start: now, rule: .weekly))
        book.addTutorial()
        book.save(Todo(title: "Arrange a pickup"))
        for title in ["Confirm the dinner reservation", "Water the plants", "Review the budget",
                      "Prepare for Friday’s call", "Buy movie tickets for Saturday night"] {
            book.save(Todo(title: title, area: family.id, inbox: false, start: now,
                           deadline: title.contains("budget") ? now : nil))
        }
        return book
    }
}

struct IntroTour: View {
    @EnvironmentObject private var planner: Planner
    @State private var step = 0
    private let headings = ["", "Keep your mind clear", "Make the most of your day", "All done", "Projects"]
    private let messages = [
        "Welcome. Here’s a quick tour to help you get started.",
        "Drop ideas into your Inbox as soon as they come to mind. Sort them when you have time.",
        "Choose a few to-dos for Today. Plan future work in Upcoming or save ideas for Someday.",
        "Completed to-dos move into your Logbook so you can look back on your progress.",
        "This is where your projects go. Would you like to start with a short tutorial project?"
    ]

    var body: some View {
        GeometryReader { geometry in
            let row = min(47, max(36, geometry.size.height * 0.066))
            let top = max(40, geometry.size.height * 0.093)
            let cardTop: [CGFloat] = [0, top + row + 14, top + row * 5 + 23,
                                      top + row * 6 + 34, top + row * 7 + 29]
            ZStack(alignment: .top) {
                Color(uiColor: .systemGroupedBackground).ignoresSafeArea()
                if step != 0 {
                    VStack(spacing: 10) {
                        highlight(1, values: [.inbox], row: row)
                        highlight(2, values: [.today, .upcoming, .anytime, .someday], row: row)
                        highlight(3, values: [.logbook], row: row)
                        Divider().padding(.vertical, 6)
                        HStack(spacing: 9) {
                            Image(systemName: "circle").foregroundStyle(.secondary)
                            Text("Meet Things for iPhone")
                            Spacer()
                        }.padding(.horizontal, 12).frame(height: row)
                            .overlay { ring(step == 4) }
                    }
                    .padding(.horizontal, 8).padding(.top, top)
                }
                if step == 0 {
                    card.frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if step == 4 {
                    card.frame(height: cardTop[step], alignment: .bottom)
                } else {
                    card.padding(.top, min(cardTop[step], geometry.size.height - 230))
                }
            }.animation(.easeInOut(duration: 0.20), value: step)
        }
    }

    private func highlight(_ index: Int, values: [Bucket], row: CGFloat) -> some View {
        VStack(spacing: 0) {
            ForEach(values) { bucket in
                HStack(spacing: 7) {
                    ListIcon(list: .smart(bucket), size: 21)
                    Text(bucket.rawValue).font(.system(size: 18, weight: .semibold))
                    Spacer()
                }.frame(height: row)
            }
        }.padding(.horizontal, 10).overlay { ring(step == index) }
    }

    private func ring(_ visible: Bool) -> some View {
        RoundedRectangle(cornerRadius: 6).stroke(visible ? ThingsColor.blue : .clear, lineWidth: 1.4)
    }

    private var card: some View {
        VStack(alignment: .leading, spacing: 10) {
            if step == 0 {
                HStack(spacing: 10) {
                    Image(systemName: "checkmark.square.fill").foregroundStyle(ThingsColor.blue)
                    Text("Things").fontWeight(.heavy)
                }.font(.system(size: 41)).frame(maxWidth: .infinity)
                    .padding(.top, 13).padding(.bottom, 19)
            } else {
                Text(headings[step]).font(.headline.bold()).accessibilityAddTraits(.isHeader)
            }
            Text(messages[step]).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            Button {
                if step == 4 { planner.finishTour(keepTutorial: true) } else { step += 1 }
            } label: {
                Text(step == 0 ? "Let’s Go!" : step == 4 ? "Sure!" : "Continue")
                    .foregroundStyle(.white).frame(maxWidth: .infinity, minHeight: 42)
                    .background(ThingsColor.blue, in: RoundedRectangle(cornerRadius: 6))
            }
            .accessibilityIdentifier("tour.next.\(step)")
            .padding(.top, 8)
            if step == 4 {
                Button { planner.finishTour(keepTutorial: false) } label: {
                    Text("No Thanks").foregroundStyle(.white).frame(maxWidth: .infinity, minHeight: 42)
                        .background(Color.gray, in: RoundedRectangle(cornerRadius: 6))
                }.accessibilityIdentifier("tour.skip")
            }
        }.foregroundStyle(.primary).tint(.white)
            .padding(.horizontal, 25).padding(.top, 25).padding(.bottom, 19)
            .frame(maxWidth: 290)
            .background {
                ZStack {
                    if step > 0 {
                        Rectangle().fill(Color(uiColor: .systemBackground)).frame(width: 25, height: 25)
                            .rotationEffect(.degrees(45))
                            .frame(maxHeight: .infinity, alignment: step == 4 ? .bottom : .top)
                            .offset(y: step == 4 ? 6 : -6)
                    }
                    RoundedRectangle(cornerRadius: 13).fill(Color(uiColor: .systemBackground))
                }.compositingGroup().shadow(color: .black.opacity(0.18), radius: 8, y: 2)
            }
    }
}
