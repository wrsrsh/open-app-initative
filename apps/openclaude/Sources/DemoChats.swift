import Foundation

enum DemoChats {
    static func library(now: Date = Date()) -> ChatLibrary {
        let meal = """
        ## Two days in the kitchen

        Here’s one way to use a single grocery list for two days. Prep the rice on the first evening and save a portion for lunch.

        ### Day 1

        - **Breakfast:** Yogurt with toasted oats and sliced pears.
        - **Lunch:** Tomato soup and a grilled cheese sandwich.
        - **Dinner:** Roast chicken, rice and steamed broccoli.
        - **Snack:** Apple slices with peanut butter.

        ### Day 2

        - **Breakfast:** Scrambled eggs with whole wheat toast and orange juice.
        - **Lunch:** Veggie wrap with hummus, cucumber and shredded cheese.
        - **Dinner:** Salmon with sweet potato and green beans.
        - **Snack:** Greek yogurt with a handful of berries.

        **A few prep tips:**

        - Chop the vegetables in one batch 🥕
        - Pack dressing in a small jar 🫙
        - Add any missing ingredients to a shopping list before you head out.
        """
        func pair(_ prompt: String, _ output: String, file: ChatAttachment? = nil) -> [ChatMessage] {
            [.init(author: .user, text: prompt, files: file.map { [$0] } ?? []),
             .init(author: .assistant, text: output, engine: .studio)]
        }
        func ago(_ minutes: Int) -> Date { now.addingTimeInterval(Double(-minutes * 60)) }
        var notes = pair("Find the action items in these print workshop notes.",
                         "## Workshop\n\n- Maya will book the studio by Friday.\n- Theo will cut the paper.", file: .fieldNotes)
        notes[1].artifact = .init(title: "Workshop tasks", revisions: [notes[1].text])
        return ChatLibrary(started: true, name: "Demo workspace", threads: [
            .init(title: "2-day meal plan", messages: pair("Can you put together two days of simple meals?", meal), modified: ago(31)),
            .init(title: "Untitled", draft: .init(text: "Notes for the book club"), modified: ago(35)),
            .init(title: "Workshop planning", project: "Print studio", starred: true, messages: notes, modified: ago(39)),
            .init(title: "Casual greeting exchange", messages: pair("Hello", "Hello! What are you working on today?"), modified: ago(102)),
            .init(title: "Two day shopping list", messages: pair("Make a grocery list for a picnic.", "## Picnic\n\n- Fresh bread\n- Cheese\n- Apples\n- Lemonade"), modified: ago(113)),
            .init(title: "Untitled", draft: .init(text: "Plan a visit to the botanical garden."), modified: ago(126))
        ], projects: ["Print studio"])
    }
}
