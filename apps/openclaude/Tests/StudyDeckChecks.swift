import Foundation

@main enum StudyDeckChecks {
    static func main() throws {
        var chat = ChatThread()
        chat.draft = ChatDraft(text: "Make flashcards", files: [.readingList])
        let reply = LocalStudio.reply(to: chat.request()!)
        var deck = StudyDeck(reply.artifact!.content)!
        precondition(deck.cards.count == 3 && deck.remaining == 3)
        precondition(deck.card?.prompt == "Letterpress" && deck.card?.answer == "printing from raised type.")
        deck.grade(correct: true)
        precondition(deck.current == 0 && deck.known.isEmpty)
        deck.reveal()
        deck.grade(correct: true)
        deck.grade(correct: true)
        precondition(deck.current == 1 && deck.remaining == 2 && !deck.revealed)
        deck.reveal()
        deck.grade(correct: false)
        deck.reveal()
        deck.grade(correct: true)
        precondition(deck.card == nil && deck.progress == 1 && deck.remaining == 1)
        deck.reviewMissed()
        precondition(deck.card?.prompt == "Kerning" && deck.order == [1])
        deck.reveal()
        deck.grade(correct: true)
        precondition(deck.remaining == 0 && deck.card == nil)
        deck.reviewMissed()
        precondition(deck.progress == 1)
        deck.reset()
        precondition(deck.current == 0 && deck.known.isEmpty && deck.order.count == 3)
        precondition(StudyDeck("### Q\n\nA\n\n### Missing\n") == nil)
        precondition(StudyDeck("### \n\nA") == nil && StudyDeck("## Empty") == nil)
        precondition(StudyDeck("### Q\n\nFirst\nSecond")?.card?.answer == "First\nSecond")
        precondition(StudyDeck("Introduction\n### Question\nAnswer") == nil)

        var mail = ChatThread()
        mail.draft = ChatDraft(text: "Draft an email about the book fair:\nWe need a venue.\nPlease confirm by Friday.")
        let answer = LocalStudio.reply(to: mail.request()!)
        let email = EmailPreview(answer.artifact!.content)!
        precondition(email.subject == "the book fair")
        precondition(email.value(short: false) == answer.artifact!.content)
        precondition(email.concise.count < email.body.count)
        precondition(email.concise.contains("We need a venue.") && email.concise.contains("Please confirm by Friday."))
        precondition(EmailPreview(email.value(short: true))?.concise == email.concise)
        precondition(EmailPreview("**Subject**\n\nNo subject here") == nil)
        print("Interactive artifact checks passed")
    }
}
