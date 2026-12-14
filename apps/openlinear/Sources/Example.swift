import Foundation

extension LinearWorkspace {
    static func example(now: Date = Date()) -> Self {
        func day(_ offset: Int) -> Date { Calendar.current.date(byAdding: .day, value: offset, to: now) ?? now }
        var workspace = Self(name: "Northstar", members: [
            .init(id: "me", name: "Alex Chen", hue: 0.56),
            .init(id: "sam", name: "Sam Reed", hue: 0.32),
            .init(id: "mira", name: "Mira Patel", hue: 0.90),
            .init(id: "jack", name: "Jack Lin", hue: 0.08),
            .init(id: "noa", name: "Noa Park", hue: 0.71)
        ], teams: [
            .init(id: "HBT", name: "Habits", icon: "circle.dotted"),
            .init(id: "MOB", name: "Mobile", icon: "iphone", next: 217),
            .init(id: "RIDE", name: "Rides", icon: "car", next: 140, projectNumber: 30)
        ], initiatives: ["Mobile experience", "Expand the mobility platform", "Global payments"], theme: "Light")
        var habit = LinearProject(title: "Habit Tracker: MVP", summary: "Help people build a daily habit without missing a beat.",
                                  overview: "Ship a lightweight first version for creating, tracking, and reviewing recurring routines.",
                                  icon: "checklist", team: "HBT", phase: .progress, priority: .high, lead: "me",
                                  start: day(-21), target: day(20), initiative: "Mobile experience",
                                  milestones: [.init(title: "Prototype", target: day(-5)), .init(title: "Private beta", target: day(12))],
                                  documents: [.init(title: "Product brief", body: "## Goals\n\n- Create a routine in under a minute\n- Record progress offline")],
                                  favorite: true)
        let health = ProjectUpdate(author: "me", health: .risk, text: "Looking into a few bugs from the demo.", created: day(-1))
        habit.updates = [health]
        workspace.save(habit, now: day(-2))
        let payments = LinearProject(title: "Support Local Payments", summary: "Allow teams to configure payment methods by region.",
                                     icon: "lightbulb.fill", team: "RIDE", phase: .progress, priority: .medium, lead: "jack",
                                     start: day(-14), target: day(60), initiative: "Global payments",
                                     milestones: [.init(title: "Merchant pilot", target: day(10)), .init(title: "General availability")],
                                     documents: [.init(title: "PRD", body: "# Local payment methods\n\nOffer region-specific choices in checkout.")],
                                     updates: [.init(author: "jack", health: .onTrack, text: "The pilot build is ready for testing.", created: day(-2))])
        workspace.save(payments)
        let routing = LinearProject(title: "Battery-aware dispatching", summary: "Route electric vehicles to trips within range.",
                                    icon: "battery.75percent", team: "RIDE", phase: .progress, priority: .high,
                                    lead: "sam", target: day(35), initiative: "Expand the mobility platform")
        workspace.save(routing)
        for (name, symbol, phase) in [("Live Delivery Tracking", "location.fill", ProjectPhase.progress),
                                       ("Scheduled Ride Booking", "calendar", .progress),
                                       ("Improved navigation", "location.circle.fill", .planned),
                                       ("Billing dashboard", "chart.bar.fill", .planned)] {
            workspace.save(LinearProject(title: name, icon: symbol, team: "MOB", phase: phase, lead: "noa",
                                         initiative: "Expand the mobility platform"))
        }

        @discardableResult
        func issue(_ title: String, _ details: String, _ project: LinearProject?, team: String = "HBT",
                   status: Workflow, priority: Priority, assigned: String?, creator: String = "sam",
                   labels: [String] = [], milestone: UUID? = nil, parent: UUID? = nil,
                   favorite: Bool = false, age: Int = 3) -> UUID {
            let issue = LinearIssue(title: title, details: details, team: team, status: status, priority: priority,
                                    assignee: assigned, creator: creator, project: project?.id, milestone: milestone, parent: parent,
                                    labels: labels, points: 3, cycle: status == .backlog ? nil : workspace.cycle,
                                    due: status.closed ? nil : day(age + 1), favorite: favorite)
            workspace.save(issue, now: day(-age))
            return issue.id
        }
        let flow = issue("Create habit creation flow", "Users should be able to set a name, icon, and weekly schedule for a new habit.",
                         habit, status: .doing, priority: .high, assigned: "me", labels: ["Feature", "iOS"],
                         milestone: habit.milestones[1].id, favorite: true, age: 4)
        issue("Choose a habit icon", "Display the icon picker on the first step.", habit, status: .todo,
              priority: .medium, assigned: "mira", labels: ["Design"], milestone: habit.milestones[1].id, parent: flow)
        issue("Review reminder settings", "Confirm that weekend settings persist.", habit, status: .review, priority: .medium,
              assigned: "me", creator: "me", labels: ["iOS"], milestone: habit.milestones[1].id)
        issue("Sketch the daily view", "Prepare a low-fidelity wireframe.", habit, status: .done, priority: .medium,
              assigned: "mira", creator: "me", labels: ["Design"], milestone: habit.milestones[0].id)
        issue("Add streak history", "Show the longest streak on the profile.", habit, status: .backlog,
              priority: .low, assigned: nil, creator: "me", labels: ["Feature"])
        issue("Unexpected rate limiting", "The connection drops when refreshing a long list.", nil, team: "MOB",
              status: .triage, priority: .medium, assigned: nil, labels: ["Bug", "iOS"])
        let local = issue("Enable local payment methods", "Update the checkout method picker and preserve the last selection.",
                          payments, team: "RIDE", status: .doing, priority: .medium, assigned: "jack",
                          labels: ["Improvement"], milestone: payments.milestones.first?.id)
        let dispatch = issue("Prioritize EV ride options for airport trips", "Show available electric vehicles first when charging allows.",
                             routing, team: "RIDE", status: .todo, priority: .urgent, assigned: "me", labels: ["Feature"], age: 1)
        workspace.comment(on: flow, text: "Can we keep the initial step to three fields?", author: "mira", now: day(-2))
        workspace.comment(on: local, text: "The region selector is ready to review.", author: "jack", now: day(-1))
        workspace.comment(on: dispatch, text: "@me Please check the new airport routing defaults.", author: "noa", now: now)
        workspace.inbox.append(.init(project: habit.id, actor: "me", summary: health.text, priority: true, created: day(-1)))
        workspace.remember(habit.id)
        workspace.remember(flow)
        return workspace
    }
}
