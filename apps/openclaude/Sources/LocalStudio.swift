import Foundation

struct LocalAnswer: Sendable {
    let text: String
    var artifact: ChatArtifact?
    var references: [ChatReference]?
}

/// Extracts material directly from the user's text. The non-generative engine
/// works in the simulator and on devices without Apple Intelligence.
enum LocalStudio {
    /// Only the instruction chooses a tool. Notes below a newline or colon
    /// remain source material, even when they contain another command.
    private enum Intent {
        case table, count, cards, code, email, plan, summary, question, general

        static func read(_ instruction: String) -> Self {
            let terms = instruction.lowercased().split { !$0.isLetter && !$0.isNumber }.map(String.init)
            let words = " " + terms.joined(separator: " ") + " "
            let cues: [(Intent, [String])] = [
                (.count, ["word count", "how many words", "count words", "count the words", "reading time"]),
                (.summary, ["summarize", "summarise", "summary", "key points", "shorter", "shorten", "condense"]),
                (.table, ["make a table", "analyze", "analyse", "total", "totals", "csv", "tsv", "statistics", "sum"]),
                (.cards, ["flashcard", "flashcards", "quiz me", "study cards"]),
                (.code, ["json", "python", "swift code", "code sample", "code example"]),
                (.email, ["email", "write to", "write a note", "send a message", "follow up"]),
                (.plan, ["plan", "checklist", "action items", "to do", "todo", "next steps", "agenda"])
            ]
            var intent = Intent.general
            var first = words.endIndex
            for (candidate, markers) in cues {
                for marker in markers {
                    if let index = words.range(of: " " + marker + " ")?.lowerBound, index < first {
                        first = index
                        intent = candidate
                    }
                }
            }
            if intent == .count { return .count }
            if intent == .table && terms.contains(where: { ["total", "totals", "sum", "statistics"].contains($0) }) {
                return .table
            }
            if let lead = terms.first {
                let question = ["what", "when", "who", "where", "why", "which", "search", "quote", "locate"]
                if question.contains(lead) || (lead == "find" && intent != .plan && intent != .count) {
                    return .question
                }
            }
            return intent == .general && instruction.contains("?") ? .question : intent
        }
    }

    static func reply(to input: Generation) -> LocalAnswer {
        let prompt = input.prompt.text
        let pieces = prompt.split(maxSplits: 1, whereSeparator: { $0.isNewline || $0 == ":" })
        let instruction = pieces.first.map(String.init) ?? ""
        let pasted = pieces.count == 2 ? String(pieces[1]).trimmed : ""
        let lower = instruction.lowercased()
        let intent = Intent.read(instruction)
        let terms = lower.split(whereSeparator: { !$0.isLetter }).map(String.init)
        let brief = input.engine == .brief || terms.contains("shorter")
        let files = input.prompt.files
        let previous = input.history.last { $0.author == .assistant && $0.state == .ready }
        let previousInput = input.history.last { $0.author == .user && !$0.files.isEmpty }
        let pointers: Set<String> = ["these", "that", "those", "shorter", "longer", "again", "above", "it", "them"]
        let continuation = pasted.isEmpty && (terms.contains { pointers.contains($0) } ||
            ["the file", "the document", "the notes", "same files", "same document"].contains { lower.contains($0) })
        let supplied: ChatMessage? = !files.isEmpty ? input.prompt : continuation ? previousInput : nil
        let material = supplied?.files ?? []
        let documentLimit = 45_000 / max(1, material.count)
        var source = material.map { String($0.body.prefix(documentLimit)) }.joined(separator: "\n")
        if source.isEmpty { source = pasted }
        if source.isEmpty && continuation { source = previous?.artifact?.content ?? previous?.text ?? "" }
        if let answer = calculate(prompt) { return answer }
        let lines = sentences(source)

        let suppliedTable = material.count == 1 && material.first.map {
            ["csv", "tsv"].contains(($0.name as NSString).pathExtension.lowercased())
        } == true
        if intent == .table || (suppliedTable && (intent == .general || intent == .summary)) {
            // Totals must cover the whole attachment, including records beyond
            // the short extract used for document searches.
            let full = material.count == 1 ? material[0].body : source
            if let table = LocalTable(full) {
                return result("Table summary", body: table.summary)
            }
            if suppliedTable || terms.contains("csv") || terms.contains("tsv") {
                return LocalAnswer(text: full.count > 180_000
                    ? "This table is too large for a local analysis. Choose a file with up to 180,000 characters."
                    : "I couldn’t read a complete table. Use a header, matching columns and closed quotes in each row.")
            }
        }
        if intent == .count {
            let count = source.split(whereSeparator: \.isWhitespace).count
            let terms = frequent(source)
            let text = """
            ## Text statistics

            - **Words**  \(count)
            - **Characters**  \(source.count)
            - **Reading time**  \(max(1, Int(ceil(Double(count) / 225)))) min at 225 words per minute

            **Frequent terms**  \(terms.prefix(6).map { "\($0.key) (\($0.value))" }.joined(separator: ", "))
            """
            return source.isEmpty ? needText("count") : LocalAnswer(text: text)
        }
        if intent == .cards {
            let cards = lines.compactMap { sentence -> String? in
                for divider in [" — ", " – ", " - ", " is ", " means ", ": "] {
                    if let range = sentence.range(of: divider),
                       range.lowerBound != sentence.startIndex, range.upperBound != sentence.endIndex {
                        return "### \(sentence[..<range.lowerBound])\n\n\(sentence[range.upperBound...])"
                    }
                }
                return nil
            }
            guard !cards.isEmpty else {
                return LocalAnswer(text: "Give me term–definition pairs, one per line. For example, **Kerning — the space between a pair of letters.**")
            }
            let deck = cards.prefix(brief ? 4 : 25).joined(separator: "\n\n")
            return result("Study cards", body: "## Study cards\n\n" + deck)
        }
        if intent == .code {
            let values = source.isEmpty ? ["First review", "Check the draft", "Share the final copy"] : Array(lines.prefix(24))
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .withoutEscapingSlashes]
            let json = (try? encoder.encode(values)).map { String(decoding: $0, as: UTF8.self) } ?? "[]"
            let lang = terms.first { ["python", "swift", "json"].contains($0) } ?? "json"
            let code = switch lang {
            case "python": "items = \(json)\nfor number, item in enumerate(items, 1):\n    print(f\"{number}. {item}\")"
            case "swift": "let items = \(json)\nfor (index, item) in items.enumerated() {\n    print(\"\\(index + 1). \\(item)\")\n}"
            default: json
            }
            let fence = String(repeating: "~", count: 3)
            let text = """
            ## \(lang == "json" ? "JSON list" : "Numbered list")

            \(source.isEmpty ? "Here is a small example." : "I extracted \(values.count) items from your text.")

            \(fence)\(lang)
            \(code)
            \(fence)

            - The order matches the source.
            - Strings that contain quotation marks are escaped.

            [JSON reference](https://www.json.org/json-en.html)
            """
            return LocalAnswer(text: text, artifact: .init(title: "List · \(lang)", revisions: [code]))
        }
        if intent == .email {
            let subject = topic(instruction, markers: ["about ", "regarding ", "for ", "on "])
            let bullets = lines.prefix(brief ? 2 : 6).map { "- " + $0 }.joined(separator: "\n")
            let title = subject.isEmpty ? "A quick follow-up" : String(subject.prefix(75))
            let body = """
            **Subject**  \(title)

            Hi there,

            \(subject.isEmpty ? "Thanks for taking the time to connect. I wanted to share a quick update." : "I’m following up about \(subject).")

            \(bullets.isEmpty ? "Could you let me know what would work best on your side?" : "Here’s what I have so far.\n\n" + bullets + "\n\nDoes this reflect what we discussed?")

            Thanks,
            """
            return result("Email draft", body: body)
        }
        if intent == .plan {
            let title = topic(instruction, markers: ["plan for ", "plan to ", "plan a ", "plan ", "checklist for ", "agenda for ", "to-do list for "])
            let heading = title.isEmpty ? "Next steps" : String(title.prefix(72))
            let actions = lines.filter { line in
                ["will ", "need ", "must ", "agreed", "should ", "todo", "by ", "action "].contains { line.lowercased().contains($0) }
            }
            let content: [String]
            if !lines.isEmpty { content = actions.isEmpty ? lines : actions }
            else {
                content = [
                    "Write down what a successful \(heading) looks like and set a deadline.",
                    "List the people, materials and budget needed for \(heading).",
                    "Choose one small part to test today. Give it a time limit.",
                    "Ask one person to review the first result and flag anything missing.",
                    "Set a date to finish the work and share the outcome.",
                    "Record what worked and one change for next time."
                ]
            }
            let steps = content.prefix(brief ? 3 : 10).enumerated().map { "\($0.offset + 1). \($0.element)" }.joined(separator: "\n")
            return result(heading, body: "## \(heading)\n\n" + steps)
        }
        if !source.isEmpty {
            let question = intent == .question
            let maxLines = brief ? 2 : 5
            if let supplied, !material.isEmpty {
                if question {
                    let matches = DocumentSearch.lookup(prompt, in: supplied, limit: brief ? 2 : 4)
                    guard !matches.isEmpty else {
                        return LocalAnswer(text: "I couldn’t find those terms in the selected files. Try a name, an exact phrase in quotation marks or a different attachment.")
                    }
                    return passages(matches, title: "Matching passages")
                }
                let highlights = ranked(lines, query: "", limit: maxLines)
                let references = highlights.compactMap { passageReference($0, in: supplied) }
                if !references.isEmpty {
                    let sampled = material.contains { $0.body.count > documentLimit }
                    let note = sampled ? "\n\nBased on the first \(documentLimit.formatted()) characters of each file." : ""
                    return passages(references, title: "Key points", note: note)
                }
            }
            let highlights = ranked(lines, query: question ? instruction : "", limit: question ? 2 : maxLines)
            guard !highlights.isEmpty else {
                return LocalAnswer(text: "I couldn’t find matching words in the selected text. Try a name or a phrase from the document.")
            }
            let header = question ? "Matching passages" : "Key points"
            let body = "## \(header)\n\n" + highlights.map { "- " + $0 }.joined(separator: "\n\n")
            return result(header, body: body)
        }
        if intent == .summary || ["rewrite", "extract", "proofread", "clean up"].contains(where: lower.contains) {
            return needText("work with")
        }
        return LocalAnswer(text: """
        ## What I can do offline

        I can work with text you provide, create structured drafts and calculate results. Try one of these prompts.

        - **Summarize** a document or find action items in your notes.
        - **Make flashcards** from a list of terms and definitions.
        - **Analyze** a CSV to see totals, averages and ranges.
        - **Calculate** (12 × 4) + 15% × 48.
        - **Write an email** about an upcoming event.

        Attach a file with the plus button or paste your notes on the next line.
        """)
    }

    private static func passageReference(_ passage: String, in document: ChatMessage) -> DocumentSearch.Hit? {
        for (order, file) in document.files.enumerated() {
            guard let range = file.body.range(of: passage, options: .literal) else { continue }
            let span = NSRange(range, in: file.body)
            let line = file.body[..<range.lowerBound].reduce(1) { $0 + ($1.isNewline ? 1 : 0) }
            let ref = ChatReference(messageID: document.id, fileID: file.id, line: line,
                                    location: span.location, length: span.length)
            return DocumentSearch.Hit(reference: ref, fileName: file.name, quote: passage, score: 0, order: order)
        }
        return nil
    }

    private static func passages(_ hits: [DocumentSearch.Hit], title: String, note: String = "") -> LocalAnswer {
        let blocks = hits.enumerated().map { index, hit in
            let fileName = hit.fileName.components(separatedBy: .newlines).joined(separator: " ")
            return "> \(hit.quote)\n\n**\(index + 1)**   \(fileName) · line \(hit.reference.line)"
        }
        let body = "## \(title)\n\n" + blocks.joined(separator: "\n\n") + note
        return LocalAnswer(text: body, artifact: .init(title: title, revisions: [body]), references: hits.map(\.reference))
    }

    private static func result(_ title: String, body: String) -> LocalAnswer {
        .init(text: body, artifact: ChatArtifact(title: title, revisions: [body]))
    }

    private static func needText(_ task: String) -> LocalAnswer {
        LocalAnswer(text: "Please add the text you’d like me to \(task). Attach a file or paste it on the next line.")
    }

    private static func topic(_ text: String, markers: [String]) -> String {
        for marker in markers {
            if let range = text.range(of: marker, options: .caseInsensitive) {
                return String(text[range.upperBound...]).trimmingCharacters(in: CharacterSet(charactersIn: " .?!"))
            }
        }
        return ""
    }

    private static func calculate(_ prompt: String) -> LocalAnswer? {
        var source = prompt.lowercased().trimmingCharacters(in: CharacterSet(charactersIn: " ?="))
        let explicitly = source.hasPrefix("calculate ")
        for leader in ["calculate ", "what is ", "what's ", "evaluate "] where source.hasPrefix(leader) {
            source.removeFirst(leader.count)
            break
        }
        source = source.replacingOccurrences(of: "% of ", with: "% * ")
        guard !source.isEmpty,
              explicitly || (source.contains(where: \.isNumber) &&
                  source.allSatisfy({ $0.isNumber || $0.isWhitespace || "().+-*/^%×÷−".contains($0) })) else { return nil }
        var parser = Arithmetic(source)
        do {
            let value = try parser.evaluate()
            return LocalAnswer(text: "## \(value.compactNumber)\n\n\(source) = **\(value.compactNumber)**")
        } catch { return LocalAnswer(text: error.localizedDescription) }
    }

    private static func sentences(_ text: String) -> [String] {
        var output: [String] = []
        var line = ""
        for char in text.prefix(50_000) {
            if char.isNewline || (char.isWhitespace && ".!?".contains(line.last ?? " ")) {
                if !line.trimmed.isEmpty { output.append(line.trimmed) }
                line = ""
            } else { line.append(char) }
        }
        if !line.trimmed.isEmpty { output.append(line.trimmed) }
        return output
    }

    private static func words(_ source: String) -> [String] {
        let excluded: Set<String> = ["the", "this", "for", "did", "will", "that", "are", "and", "you", "have", "has", "what", "was", "who", "why", "where", "when", "from", "with", "its", "can", "how", "about", "should", "our", "they", "their"]
        return source.lowercased().split { !$0.isLetter && !$0.isNumber }.map(String.init)
            .filter { $0.count >= 3 && !excluded.contains($0) }
    }

    private static func frequent(_ text: String) -> [(key: String, value: Int)] {
        var count: [String: Int] = [:]
        for word in words(text) { count[word, default: 0] += 1 }
        return count.sorted { $0.value == $1.value ? $0.key < $1.key : $0.value > $1.value }
    }

    private static func ranked(_ lines: [String], query: String, limit: Int) -> [String] {
        guard !lines.isEmpty else { return [] }
        let targets = Set(words(query))
        let weights = Dictionary(uniqueKeysWithValues: frequent(lines.joined(separator: " ")).prefix(25).map { ($0.key, $0.value) })
        let scores = lines.enumerated().map { index, line -> (Int, Double) in
            let terms = Set(words(line))
            let score = terms.reduce(0) { $0 + (weights[$1] ?? 0) }
            let value = targets.isEmpty ? Double(score) / sqrt(Double(max(1, terms.count))) : Double(terms.intersection(targets).count)
            return (index, value)
        }
        let chosen = scores.filter { targets.isEmpty || $0.1 > 0 }.sorted {
            $0.1 == $1.1 ? $0.0 < $1.0 : $0.1 > $1.1
        }.prefix(limit).map { $0.0 }.sorted()
        return chosen.map { String(lines[$0].prefix(800)) }
    }
}
