import Foundation

@main
struct ReplyBlockChecks {
    static func main() {
        let input = """
        ## Heading

        - **First** item
        2. Ordered item
        > Quoted text
        ~~~python
        def greet(name):
            return "Hello, " + name

        ~~~
        ---
        <script>alert(1)</script>
        """
        let result = ReplyBlock.parse(input)
        precondition(result.count == 7 && result[0].kind == .heading(2))
        precondition(result[1].kind == .bullet("•") && result[2].kind == .bullet("2."))
        precondition(result[3].kind == .quote && result[4].kind == .code("python"))
        precondition(result[4].text == "def greet(name):\n    return \"Hello, \" + name\n")
        precondition(result[5].kind == .divider && result[6].kind == .paragraph)
        precondition(ReplyBlock.parse("~~~txt\n  part").first?.text == "  part")
        precondition(!ReplyBlock.webLink(URL(string: "file:///tmp/test")!))
        precondition(!ReplyBlock.webLink(URL(string: "javascript:alert(1)")!))
        precondition(!ReplyBlock.webLink(URL(string: "https://someone@host.example/file")!))
        precondition(ReplyBlock.webLink(URL(string: "https://example.com/file")!))
        print("Markdown checks passed: structure, incomplete streams, verbatim code, and web link boundaries")
    }
}
