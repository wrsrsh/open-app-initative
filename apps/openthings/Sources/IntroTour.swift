import SwiftUI

extension TaskBook {
    static func practice() -> Self {
        let now = Calendar.current.startOfDay(for: Date())
        let family = Area(title: "Family", collapsed: true)
        let work = Area(title: "Work", collapsed: true)
        let money = Area(title: "Money matters", collapsed: true)
        let meeting = Project(title: "Project 101")
        let weekend = Project(title: "Plan a weekend trip", start: .someday)
        var book = TaskBook(areas: [family, work, money], projects: [weekend])
        book.addTutorial()
        book.projects.insert(meeting, at: 0)
        book.save(Todo(title: "Feed the cat", checks: [.init(text: "Fill the water bowl")], tags: ["Home"],
                       inbox: false, start: now, evening: true, deadline: now))
        book.save(Todo(title: "Meeting with John", checks: [.init(text: "Review the agenda")], tags: ["Projects"],
                       project: meeting.id, inbox: false, start: now, rule: .weekly))
        book.save(Todo(title: "Arrange a pickup"))
        for title in ["Confirm the dinner reservation", "Water the plants", "Review the budget",
                      "Prepare for Friday’s call", "Buy movie tickets for Saturday night"] {
            let area = title.hasPrefix("Buy movie tickets") ? nil : family.id
            book.save(Todo(title: title, area: area, inbox: false, start: now,
                           deadline: title.contains("budget") ? now : nil))
        }
        return book
    }
}

struct IntroTour: View {
    @EnvironmentObject private var planner: Planner
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var step = 0
    private var existing: Project? { planner.book.tutorial }
    private let headings = ["", "Keep your mind clear", "Make the most of your day", "All done", "Projects"]
    private let messages = [
        "Welcome. Here’s a quick tour to help you get started.",
        "Drop ideas into your Inbox as soon as they come to mind. Sort them when you have time.",
        "Choose a few to-dos for Today. Set a date to see future plans in Upcoming, or save an idea for Someday.",
        "Completed to-dos move into your Logbook so you can look back on your progress.",
        "A project keeps related to-dos together. We’ve made one with examples to try at your own pace. Would you like to keep it?"
    ]

    var body: some View {
        GeometryReader { geometry in
            if typeSize >= .xxLarge || geometry.size.height < 580 {
                compactTour
            } else {
                positionedTour
            }
        }
        .safeAreaInset(edge: .top, spacing: 0) {
            if planner.replayingTour {
                HStack {
                    Spacer()
                    Button("Close Tour") { planner.finishTour(keepTutorial: false) }
                        .accessibilityIdentifier("tour.close")
                }
                .padding(.horizontal, 20).padding(.vertical, 8)
                .background(Color(uiColor: .systemGroupedBackground))
            }
        }
    }

    private var compactTour: some View {
        ScrollView {
            VStack(spacing: 24) {
                if step == 1 { highlight(1, values: [.inbox], row: 44) }
                if step == 2 { highlight(2, values: [.today, .upcoming, .anytime, .someday], row: 44) }
                if step == 3 { highlight(3, values: [.logbook], row: 44) }
                card
                if step == 4 {
                    Label(existing?.title ?? "Meet Things for iPhone", systemImage: "circle")
                        .padding(12).frame(maxWidth: .infinity, alignment: .leading)
                        .overlay { ring(true) }
                }
            }.padding(20)
        }.id(step).background(Color(uiColor: .systemGroupedBackground).ignoresSafeArea())
    }

    private var positionedTour: some View {
        GeometryReader { geometry in
            let row = min(47, max(32, geometry.size.height * 0.061))
            let top = max(30, geometry.size.height * 0.076)
            let cardTop: [CGFloat] = [0, top + row + 14, top + row * 5 + 23,
                                      top + row * 6 + 34, top + row * 6 + 40]
            ZStack(alignment: .top) {
                Color(uiColor: .systemGroupedBackground).ignoresSafeArea()
                if step != 0 {
                    VStack(spacing: 10) {
                        highlight(1, values: [.inbox], row: row)
                        if step >= 2 { highlight(2, values: [.today, .upcoming, .anytime, .someday], row: row) }
                        if step >= 3 { highlight(3, values: [.logbook], row: row) }
                        if step == 4 {
                            Divider().padding(.vertical, 6)
                            HStack(spacing: 9) {
                                Image(systemName: "circle").foregroundStyle(.secondary)
                                Text(existing?.title ?? "Meet Things for iPhone").lineLimit(1)
                                Spacer()
                            }.padding(.horizontal, 12).frame(height: row)
                                .overlay { ring(true) }
                        }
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
                    Text(bucket.rawValue).font(.headline)
                    Spacer()
                }.frame(minHeight: row)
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
                    ZStack {
                        RoundedRectangle(cornerRadius: 7).fill(ThingsColor.blue).frame(width: 40, height: 46)
                        RoundedRectangle(cornerRadius: 4).fill(.white).frame(width: 31, height: 31).offset(y: -3)
                        Image(systemName: "checkmark").font(.system(size: 24, weight: .bold))
                            .foregroundStyle(Color(uiColor: .darkGray)).offset(y: -3)
                        Capsule().fill(.white).frame(width: 14, height: 3).offset(y: 17)
                    }
                    Text("Things").fontWeight(.heavy).tracking(-0.6).foregroundStyle(Color.primary.opacity(0.84))
                        .foregroundStyle(Color(uiColor: .label).opacity(0.80))
                }.font(.system(size: 41)).frame(maxWidth: .infinity)
                    .padding(.top, 13).padding(.bottom, 19)
            } else {
                Text(headings[step]).font(.headline.bold()).accessibilityAddTraits(.isHeader)
            }
            Text(step == 4 && existing != nil ? "Your tutorial project and completed to-dos are just as you left them." : messages[step]).foregroundStyle(.primary.opacity(0.79)).lineSpacing(1).fixedSize(horizontal: false, vertical: true)
            Button {
                if step == 4 { planner.finishTour(keepTutorial: true) } else { step += 1 }
            } label: {
                Text(step == 0 ? "Let’s Go!" : step == 4 ? (existing == nil ? "Sure!" : "Done") : "Continue")
                    .foregroundStyle(.white).frame(maxWidth: .infinity, minHeight: 42)
                    .background(ThingsColor.blue, in: RoundedRectangle(cornerRadius: 6))
            }
            .overlay {
                RoundedRectangle(cornerRadius: 8).stroke(ThingsColor.blue, lineWidth: 1.7)
                    .padding(-5).allowsHitTesting(false)
            }
            .accessibilityIdentifier("tour.next.\(step)")
            .padding(.top, 8)
            if step == 4 && existing == nil {
                Button { planner.finishTour(keepTutorial: false) } label: {
                    Text("No Thanks").foregroundStyle(.white).frame(maxWidth: .infinity, minHeight: 42)
                        .background(Color.gray, in: RoundedRectangle(cornerRadius: 6))
                }.accessibilityIdentifier("tour.skip")
            }
        }.foregroundStyle(.primary).tint(.white)
            .padding(.horizontal, 25).padding(.top, 27).padding(.bottom, 22)
            .frame(maxWidth: typeSize >= .xxLarge ? .infinity : 290)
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
