import Foundation

/// Arithmetic grammar for local calculations. Input is never evaluated as code.
struct Arithmetic {
    enum Failure: LocalizedError {
        case syntax, division, range
        var errorDescription: String? {
            switch self {
            case .syntax: "Check the expression. I can use numbers, parentheses, +, −, ×, ÷, ^ and %."
            case .division: "Division by zero has no finite result."
            case .range: "The expression exceeds the calculator’s range."
            }
        }
    }
    private var chars: [Character]
    private var index = 0

    init(_ expression: String) {
        chars = Array(expression.replacingOccurrences(of: "×", with: "*")
            .replacingOccurrences(of: "÷", with: "/").replacingOccurrences(of: "−", with: "-"))
    }

    mutating func evaluate() throws -> Double {
        guard chars.count < 512 else { throw Failure.range }
        let result = try sum()
        guard index == chars.count else { throw Failure.syntax }
        guard result.isFinite else { throw Failure.range }
        return result
    }

    private mutating func eat(_ char: Character) -> Bool {
        while index < chars.count && chars[index].isWhitespace { index += 1 }
        guard index < chars.count, chars[index] == char else { return false }
        index += 1
        return true
    }

    private mutating func sum() throws -> Double {
        var value = try product()
        while true {
            if eat("+") { value += try product() }
            else if eat("-") { value -= try product() }
            else { return value }
        }
    }

    private mutating func product() throws -> Double {
        var value = try unary()
        while true {
            if eat("*") { value *= try unary() }
            else if eat("/") {
                let divisor = try unary()
                guard divisor != 0 else { throw Failure.division }
                value /= divisor
            } else { return value }
        }
    }

    private mutating func unary() throws -> Double {
        if eat("-") { return -(try unary()) }
        if eat("+") { return try unary() }
        var value: Double
        if eat("(") {
            value = try sum()
            guard eat(")") else { throw Failure.syntax }
        } else {
            let start = index
            while index < chars.count && (chars[index].isNumber || chars[index] == ".") { index += 1 }
            guard let numeric = Double(String(chars[start..<index])) else { throw Failure.syntax }
            value = numeric
        }
        if eat("%") { value /= 100 }
        if eat("^") { value = pow(value, try unary()) }
        return value
    }
}

struct LocalTable {
    let headers: [String]
    let rows: [[String]]

    init?(_ source: String) {
        guard source.count <= 180_000 else { return nil }
        let sample = source
        let delimiter: Character = sample.prefix(400).contains("\t") ? "\t" : ","
        var rows: [[String]] = []
        var row: [String] = []
        var value = ""
        var quoted = false
        var previousQuote = false
        for character in sample {
            if character == "\"" {
                if !quoted && previousQuote { value.append("\"") }
                previousQuote = quoted
                quoted.toggle()
                continue
            }
            previousQuote = false
            if !quoted && (character == delimiter || character.isNewline) {
                row.append(value.trimmed)
                value = ""
                if character.isNewline {
                    if !row.allSatisfy(\.isEmpty) { rows.append(row) }
                    row = []
                }
            } else { value.append(character) }
        }
        if !value.isEmpty || !row.isEmpty { row.append(value.trimmed); rows.append(row) }
        guard !quoted, rows.count >= 2, rows[0].count >= 2, rows[0].count < 61,
              rows.allSatisfy({ $0.count == rows[0].count }) else { return nil }
        self.headers = rows.removeFirst()
        self.rows = rows
    }

    private func cell(_ value: String) -> String {
        var result = ""
        for character in value.prefix(100) {
            if character.isNewline { result += " ↵ "; continue }
            if "\\|*_\u{60}[]<>~".contains(character) { result.append("\\") }
            result.append(character)
        }
        if value.count > 100 { result += "…" }
        return result
    }

    private var preview: String {
        let visible = Array(headers.indices.prefix(6))
        let sample = rows.prefix(8)
        let titles = visible.map { headers[$0].isEmpty ? "Column \($0 + 1)" : headers[$0] }
        let alignments = visible.map { column in
            let nonempty = rows.lazy.map { $0[column] }.filter { !$0.isEmpty }
            return !nonempty.isEmpty && nonempty.allSatisfy { Double($0)?.isFinite == true } ? "---:" : "---"
        }
        func row(_ values: [String]) -> String {
            "| " + values.map(cell).joined(separator: " | ") + " |"
        }
        var body = [row(titles), row(alignments)]
        for values in sample {
            body.append(row(visible.map { values[$0] }))
        }
        var caption = "### Preview"
        if sample.count != rows.count || visible.count != headers.count {
            caption += " · first \(sample.count) rows and \(visible.count) columns"
        }
        return caption + "\n\n" + body.joined(separator: "\n")
    }

    var summary: String {
        var lines = ["## Table summary", "\(rows.count) rows · \(headers.count) columns"]
        for (index, title) in headers.enumerated() {
            let values = rows.map { $0[index] }.filter { !$0.isEmpty }
            let numbers = values.compactMap(Double.init).filter(\.isFinite)
            let field = title.isEmpty ? "Column \(index + 1)" : cell(title)
            guard !values.isEmpty else { lines.append("- **\(field)**  Empty"); continue }
            if numbers.count == values.count {
                let sum = numbers.reduce(0, +)
                let average = sum / Double(numbers.count)
                lines.append("- **\(field)**  Total \(sum.compactNumber) · mean \(average.compactNumber) · range \(numbers.min()!.compactNumber)–\(numbers.max()!.compactNumber)")
            } else {
                lines.append("- **\(field)**  \(Set(values).count) distinct values · \(rows.count - values.count) missing")
            }
        }
        lines.append(preview)
        return lines.joined(separator: "\n\n")
    }
}

extension Double {
    var compactNumber: String {
        formatted(.number.locale(Locale(identifier: "en_US")).precision(.significantDigits(1...12)))
    }
}
