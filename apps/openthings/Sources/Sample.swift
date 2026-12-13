import Foundation

extension TaskBook {
    static func sample(now: Date = Date(), calendar: Calendar = .current) -> Self {
        let family = Area(title: "Family")
        let work = Area(title: "Work")
        let personal = Area(title: "Personal")
        let slides = Heading(title: "Slides and notes")
        let preparation = Heading(title: "Preparation")
        let rome = Project(title: "Vacation in Rome", area: family.id)
        let bike = Project(title: "Buy a New Bike", area: family.id)
        let party = Project(title: "Throw Party for Eve", area: family.id)
        let deck = Project(title: "Prepare Presentation",
                           notes: "Keep both the talk and slides simple. What are the most important facts everyone should take away?",
                           area: work.id, headings: [slides, preparation])
        let onboarding = Project(title: "Onboard Julia", area: work.id)
        let guide = Project(title: "Write User Guide", area: work.id)
        let marathon = Project(title: "Run a Marathon", area: personal.id)
        var book = TaskBook(areas: [family, work, personal],
                            projects: [rome, bike, party, deck, onboarding, guide, marathon])
        func day(_ offset: Int) -> Date {
            calendar.date(byAdding: .day, value: offset, to: calendar.startOfDay(for: now)) ?? now
        }
        func add(_ title: String, in project: Project? = nil, area: Area? = nil,
                 heading: Heading? = nil, start: Int? = nil, evening: Bool = false, deadline: Int? = nil,
                 notes: String = "", checks: [String] = [], tags: [String] = [], done: Int? = nil) {
            let todo = Todo(title: title, notes: notes, checks: checks.map { Check(text: $0) }, tags: tags,
                            project: project?.id, area: area?.id, heading: heading?.id,
                            inbox: project == nil && area == nil && start == nil && done == nil,
                            start: start.map(day), evening: evening, deadline: deadline.map(day), completed: done.map(day))
            book.save(todo)
        }

        add("Choose a site for our summer trip", notes: """
            Campgrounds within a day’s drive

            1. *Lakeview Campground*
               - Boat rentals by the hour
               - Pets welcome on a leash
               - No cell reception near the lake

            2. *Mountain Ridge Retreat*
               - Sunrise over the valley
               - Excellent hiking trails

            3. *Sunset Fields Park*
               - Picnic tables and a playground

            Check *weather conditions* before driving up.
            """)
        add("Get the kitchen scales fixed")
        add("Borrow Emma’s travel guide", in: rome, start: 0)
        add("Finish expense report", area: work, start: 0, deadline: 0)
        add("Confirm conference call for Friday", area: work, start: 0)
        add("Organize team lunch", in: onboarding, start: 0)
        add("Revise introduction", in: deck, heading: slides, notes: "Start with the customer story from Prague.")
        add("Review milestones from last quarter", in: deck, heading: slides, start: 0)
        add("Collect sales statistics", in: deck, heading: slides)
        add("Print handouts for attendees", in: deck, heading: slides,
            checks: ["Print a proof", "Check colors", "Print 24 copies", "Bring a spare set"])
        add("Ask John to proofread the slides", in: deck, heading: preparation, tags: ["Waiting"])
        add("Back up presentation to shared drive", in: deck, heading: preparation, tags: ["Office"])
        add("Time a full rehearsal", in: deck, heading: preparation, tags: ["Office"])
        add("Add contact details to last slide", in: deck, heading: preparation)
        add("Make dinner reservation", in: party, start: 0, evening: true)
        add("Pack bag for Olivia’s field trip", area: family, start: 0, evening: true,
            checks: ["Lunch", "Water bottle", "Hat"])
        add("Read article about nutrition", in: marathon, start: 0, evening: true,
            notes: "Pay attention to the section on long training runs.")
        add("Check out restaurants", in: party, start: 1)
        add("Resubmit design proposal", area: work, start: 1)
        add("Order office supplies", area: work, start: 2, checks: ["Pencils", "Notebooks"], tags: ["Office"])
        add("Buy a gift for Eve", in: party, start: 2, tags: ["Errand"])
        add("Plan weekend hiking trip", area: family, start: 2)
        add("Practice Italian for 10 minutes", in: rome, start: 2)
        add("Compare commuter bikes", in: bike, start: 3, tags: ["Errand"])
        add("Find a hotel near the station", in: rome, start: 5)
        add("Draft outline", in: guide, start: 7)
        add("Check passport expiry dates", in: rome, done: -1)
        add("Book flights", in: rome, done: -1)
        add("Try out a folding bike", in: bike, done: -1)
        add("Reserve the auditorium", in: deck, done: -2)
        add("Set up email account", in: onboarding, done: -4)
        book.save(Todo(title: "Learn watercolor painting", area: personal.id, inbox: false, someday: true))
        book.save(Todo(title: "Plan a train trip through the Alps", area: family.id, inbox: false, someday: true))
        return book
    }
}
