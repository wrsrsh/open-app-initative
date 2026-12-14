@main
enum JacketChecks {
    static func main() {
        func art(_ id: String, _ title: String = "", audio: Bool = false, imported: Bool = false,
                 poem: Bool = false, classics: Bool = false) -> JacketArt {
            JacketArt(id: id, title: title, audio: audio, imported: imported, poem: poem, classics: classics)
        }

        precondition(art("pride") == .austen(green: false))
        precondition(art("pride", classics: true) == .austen(green: true))
        precondition(art("prideAudio", audio: true) == .austen(green: true))
        precondition(art("frankenstein") == .eye)
        precondition(art("frankenstein", classics: true) == .alpine)
        for id in ["pride", "frankenstein"] {
            let standard = art(id).artworkDescription
            let classic = art(id, classics: true).artworkDescription
            precondition(standard != nil && classic != nil && standard != classic)
        }
        for id in ["magi", "heart", "cat"] {
            precondition(art(id, audio: true) == .story)
        }
        precondition(art("dover", audio: true, poem: true) == .poem)
        precondition(art("gulliver") == .lettering && art("meditations") == .lettering)
        precondition(art("gatsby") == .publication)
        precondition(art("document", imported: true) == .publication)

        let titles = ["A Christmas Eve Reading", "The Black Cat", "読書 • 聴く", "L’été au lac",
                      String(repeating: "x", count: 200)]
        for title in titles {
            for id in ["6C827", "magi", "prideAudio"] {
                let imported = art(id, title, audio: true, imported: true, classics: true)
                precondition(imported == .recording(title: title))
                precondition(imported.artworkDescription?.hasSuffix(title) == true)
            }
        }
        precondition(art("unlisted", "A new episode", audio: true) == .recording(title: "A new episode"))
        print("Jackets passed for both Classics variants, catalog formats and 15 imported audiobook cases")
    }
}
