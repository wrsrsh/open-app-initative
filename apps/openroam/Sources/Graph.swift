import Foundation

enum RoamDate {
    static func title(_ date: Date, calendar: Calendar = .current) -> String {
        var calendar = calendar
        calendar.locale = Locale(identifier: "en_US_POSIX")
        let day = calendar.component(.day, from: date)
        let suffix: String
        switch day {
        case 1, 21, 31: suffix = "st"
        case 2, 22: suffix = "nd"
        case 3, 23: suffix = "rd"
        default: suffix = "th"
        }
        let month = calendar.component(.month, from: date)
        let months = calendar.monthSymbols
        let name = months.indices.contains(month - 1) ? months[month - 1] : "Month \(month)"
        return "\(name) \(day)\(suffix), \(calendar.component(.year, from: date))"
    }

    /// Draft keys contain published daily-note titles. Interpret the calendar
    /// day locally even if the device's clock has since changed time zones.
    static func date(named name: String, calendar: Calendar = .current) -> Date? {
        var calendar = calendar
        calendar.locale = Locale(identifier: "en_US_POSIX")
        let parts = name.split(separator: " ")
        guard parts.count == 3,
              let month = calendar.monthSymbols.firstIndex(of: String(parts[0])),
              let day = Int(parts[1].prefix(while: \.isNumber)), (1...31).contains(day),
              let year = Int(parts[2]), (1...9999).contains(year),
              let stamp = calendar.date(from: DateComponents(year: year, month: month + 1, day: day, hour: 12)),
              title(stamp, calendar: calendar) == name else { return nil }
        return calendar.startOfDay(for: stamp)
    }

    static func time(_ date: Date, calendar: Calendar = .current) -> String {
        String(format: "%02d:%02d", calendar.component(.hour, from: date), calendar.component(.minute, from: date))
    }
}

struct RoamToken: Equatable {
    enum Kind: Equatable { case page, tag, block }
    var kind: Kind
    var text: String
    var range: NSRange

    static func parse(_ text: String) -> [Self] {
        let pattern = #"(#?)\[\[([^\[\]\n]+)\]\]|(?<![\p{L}\p{N}])#([\p{L}\p{N}_/-]+)|\(\(([a-zA-Z0-9_-]+)\)\)"#
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return [] }
        let source = text as NSString
        return regex.matches(in: text, range: NSRange(location: 0, length: source.length)).compactMap { match in
            func value(_ group: Int) -> String? {
                let range = match.range(at: group)
                return range.location == NSNotFound ? nil : source.substring(with: range)
            }
            if let name = value(2) {
                let kind: Kind = value(1) == "#" ? .tag : .page
                return Self(kind: kind, text: name.trimmingCharacters(in: .whitespaces), range: match.range)
            }
            if let name = value(3) { return Self(kind: .tag, text: name, range: match.range) }
            if let id = value(4) { return Self(kind: .block, text: id, range: match.range) }
            return nil
        }
    }
}

enum OutlineTaskState: String, CaseIterable {
    case open = "TODO", done = "DONE", canceled = "CANCELED"

    var prefix: String { "{{[[\(rawValue)]]}}" }
    var icon: String {
        switch self {
        case .open: "square"
        case .done: "checkmark.square.fill"
        case .canceled: "minus.square"
        }
    }
    var next: Self { self == .open ? .done : .open }
    var action: String {
        switch self {
        case .open: "Reopen Task"
        case .done: "Complete Task"
        case .canceled: "Cancel Task"
        }
    }
}

struct OutlineBlock: Identifiable, Codable, Equatable {
    var id = UUID()
    var text: String
    var level = 0
    var folded = false
    var heading = 0
    var starred = false
    var uid: String { String(id.uuidString.replacingOccurrences(of: "-", with: "").prefix(12)).lowercased() }
    var reference: String { "((\(uid)))" }
    var tokens: [RoamToken] { RoamToken.parse(text) }
    var links: [String] { tokens.filter { $0.kind != .block }.map(\.text) }
    var task: OutlineTaskState? {
        OutlineTaskState.allCases.first { text.hasPrefix($0.prefix) }
    }
    var checked: Bool? {
        switch task {
        case .open: false
        case .done: true
        case .canceled, nil: nil
        }
    }
    var body: String {
        guard let task else { return text }
        return String(text.dropFirst(task.prefix.count)).trimmingCharacters(in: .whitespaces)
    }
    mutating func setTask(_ status: OutlineTaskState) { text = status.prefix + " " + body }
    mutating func toggle() { setTask(task?.next ?? .open) }

    mutating func renameLinks(from old: String, to new: String) {
        for token in tokens.reversed()
            where token.kind != .block && token.text.caseInsensitiveCompare(old) == .orderedSame {
            if task != nil && token.range.location == 2 { continue }
            let prefix = token.kind == .tag ? "#" : ""
            text = (text as NSString).replacingCharacters(in: token.range, with: prefix + "[[\(new)]]")
        }
    }
}

struct OutlinePage: Identifiable, Codable, Equatable {
    var id = UUID()
    var title: String
    var blocks: [OutlineBlock] = []
    var pinned = false
    var modified = Date()
    var trashed: Date?
    var daily: Date?

    func index(_ id: UUID) -> Int? { blocks.firstIndex { $0.id == id } }
    func branch(_ index: Int) -> Range<Int> {
        var limit = index + 1
        while limit < blocks.count && blocks[limit].level > blocks[index].level { limit += 1 }
        return index..<limit
    }
    func hasChildren(_ id: UUID) -> Bool {
        guard let i = index(id) else { return false }
        return i + 1 < blocks.count && blocks[i + 1].level > blocks[i].level
    }

    func visible(root: UUID? = nil) -> [OutlineBlock] {
        let range = root.flatMap(index).map(branch) ?? blocks.indices
        var rows: [OutlineBlock] = []
        var i = range.lowerBound
        while i < range.upperBound {
            rows.append(blocks[i])
            i = blocks[i].folded ? branch(i).upperBound : i + 1
        }
        return rows
    }

    @discardableResult
    mutating func append(_ text: String, after source: UUID? = nil, child: Bool = false) -> UUID {
        var item = OutlineBlock(text: text)
        if let source, let i = index(source) {
            item.level = blocks[i].level + (child ? 1 : 0)
            if child { blocks[i].folded = false }
            blocks.insert(item, at: branch(i).upperBound)
        } else { blocks.append(item) }
        return item.id
    }

    mutating func adjust(_ id: UUID, indent: Bool) {
        guard let i = index(id) else { return }
        let range = branch(i)
        let level = blocks[i].level
        if indent {
            guard i > 0, blocks[i - 1].level >= level,
                  let sibling = blocks[..<i].lastIndex(where: { $0.level == level }) else { return }
            blocks[sibling].folded = false
            for j in range { blocks[j].level += 1 }
        } else {
            guard level > 0, let parent = blocks[..<i].lastIndex(where: { $0.level == level - 1 }) else { return }
            let end = branch(parent).upperBound
            var moving = Array(blocks[range])
            for j in moving.indices { moving[j].level -= 1 }
            blocks.removeSubrange(range)
            blocks.insert(contentsOf: moving, at: end - moving.count)
        }
    }

    mutating func move(_ id: UUID, before target: UUID) {
        guard let i = index(id), let j = index(target), !branch(i).contains(j) else { return }
        let moving = take(id)
        guard let position = index(target) else { return }
        let depth = blocks[position].level
        blocks.insert(contentsOf: moving.map { block in
            var adjusted = block
            adjusted.level += depth
            return adjusted
        }, at: position)
    }

    mutating func take(_ id: UUID) -> [OutlineBlock] {
        guard let i = index(id) else { return [] }
        let depth = blocks[i].level
        let range = branch(i)
        var result = Array(blocks[range])
        blocks.removeSubrange(range)
        for j in result.indices { result[j].level -= depth }
        return result
    }

    func ancestors(of id: UUID) -> [OutlineBlock] {
        guard let i = index(id), blocks[i].level > 0 else { return [] }
        var level = blocks[i].level
        var path: [OutlineBlock] = []
        for item in blocks[..<i].reversed() where item.level < level {
            path.append(item)
            level = item.level
            if level == 0 { break }
        }
        return path.reversed()
    }

    mutating func reveal(_ id: UUID) {
        let targets = Set(ancestors(of: id).map(\.id) + [id])
        for index in blocks.indices where targets.contains(blocks[index].id) { blocks[index].folded = false }
    }

    func previousSibling(of id: UUID) -> UUID? {
        guard let i = index(id) else { return nil }
        let parentLevel = blocks[i].level
        guard let previous = blocks[..<i].last(where: { $0.level <= parentLevel }),
              previous.level == parentLevel else { return nil }
        return previous.id
    }

    @discardableResult
    mutating func mergePrevious(_ id: UUID) -> UUID? {
        guard let previous = previousSibling(of: id), let i = index(id), let j = index(previous) else { return nil }
        let suffix = blocks[i].body
        if !suffix.isEmpty {
            if !blocks[j].text.isEmpty && blocks[j].text.last?.isWhitespace == false { blocks[j].text += " " }
            blocks[j].text += suffix
        }
        blocks[j].folded = false
        blocks.remove(at: i)
        return previous
    }

    /// Moving back out of a focused branch should restore the old branch location.
    func removedBranch(_ id: UUID) -> RemovedBranch? {
        guard let i = index(id) else { return nil }
        let range = branch(i)
        let next = blocks.indices.contains(range.upperBound) ? blocks[range.upperBound].id : nil
        return .init(page: self.id, parent: ancestors(of: id).last?.id, next: next, rows: Array(blocks[range]))
    }

    @discardableResult
    mutating func restore(_ branch: RemovedBranch) -> Bool {
        guard branch.page == id, let first = branch.rows.first,
              Set(blocks.map(\.id)).isDisjoint(with: branch.rows.map(\.id)) else { return false }
        let parent = branch.parent.flatMap(index)
        let level = parent.map { blocks[$0].level + 1 } ?? 0
        let destination: Int
        if let next = branch.next.flatMap(index), blocks[next].level == level,
           ancestors(of: blocks[next].id).last?.id == parent.map({ blocks[$0].id }) {
            destination = next
        } else if let parent { destination = self.branch(parent).upperBound }
        else { destination = blocks.endIndex }
        let rows = branch.rows.map { original in
            var row = original
            row.level = level + original.level - first.level
            return row
        }
        blocks.insert(contentsOf: rows, at: destination)
        reveal(first.id)
        return true
    }

    var markdown: String {
        let lines = blocks.map { item in
            let indent = String(repeating: "  ", count: max(0, item.level))
            let value = item.text.replacingOccurrences(of: "{{[[TODO]]}}", with: "[ ]")
                .replacingOccurrences(of: "{{[[DONE]]}}", with: "[x]")
                .replacingOccurrences(of: "{{[[CANCELED]]}}", with: "[-]")
            return indent + "- " + value
        }
        return "# " + title + "\n\n" + lines.joined(separator: "\n")
    }
}

/// Held only for the current editing session. Graph exports never include
/// deleted text, and closing the graph discards its block recovery buffer.
/// A selection must belong to the block's current text. Keep offsets on
/// character boundaries so a split cannot separate an emoji or a combining mark.
struct OutlineSelection {
    let text: String
    let bounds: Range<String.Index>

    init(_ text: String, range: Range<String.Index>? = nil) {
        self.text = text
        if let range,
           range.lowerBound == text.endIndex || text.indices.contains(range.lowerBound),
           range.upperBound == text.endIndex || text.indices.contains(range.upperBound) {
            bounds = range
        } else {
            bounds = text.endIndex..<text.endIndex
        }
    }

    var before: String { String(text[..<bounds.lowerBound]) }

    func inserting(_ value: String, replacing prefix: String = "") -> (text: String, caret: String.Index)? {
        var start = bounds.lowerBound
        if !prefix.isEmpty {
            guard let trigger = text[..<start].range(of: prefix, options: .backwards) else { return nil }
            start = trigger.lowerBound
        }
        let left = String(text[..<start]) + value
        let updated = left + text[bounds.upperBound...]
        let caret = updated.index(updated.startIndex, offsetBy: left.count, limitedBy: updated.endIndex) ?? updated.endIndex
        return (updated, caret)
    }

    var split: String { before + "\n" + text[bounds.upperBound...] }
}

extension OutlinePage {
    /// Apply an editor Return or multiline paste as one operation. Descendants
    /// remain attached to the original block, including any hidden by a fold.
    @discardableResult
    mutating func splitBlock(_ id: UUID, text: String, child: Bool = false) -> UUID? {
        guard let index = index(id) else { return nil }
        let pieces = text.split(omittingEmptySubsequences: false, whereSeparator: \.isNewline)
        guard pieces.count > 1 else { return nil }
        let target = branch(index).upperBound
        let level = blocks[index].level + (child ? 1 : 0)
        let newBlocks = pieces.dropFirst().map { OutlineBlock(text: String($0), level: level) }
        blocks[index].text = String(pieces[0])
        if child { blocks[index].folded = false }
        blocks.insert(contentsOf: newBlocks, at: target)
        return newBlocks.last?.id
    }

    func nextSibling(of id: UUID) -> UUID? {
        guard let i = index(id) else { return nil }
        let next = branch(i).upperBound
        guard next < blocks.count, blocks[next].level == blocks[i].level else { return nil }
        return blocks[next].id
    }

    @discardableResult
    mutating func moveSibling(_ id: UUID, down: Bool) -> Bool {
        if down {
            guard let next = nextSibling(of: id) else { return false }
            move(next, before: id)
        } else {
            guard let previous = previousSibling(of: id) else { return false }
            move(id, before: previous)
        }
        return true
    }
}

struct RemovedBranch {
    let page: UUID
    let parent: UUID?
    let next: UUID?
    let rows: [OutlineBlock]
}

struct RoamHit: Identifiable {
    let page: UUID
    let title: String
    let block: OutlineBlock
    var id: UUID { block.id }
}

enum CaptureDestination: Codable, Equatable {
    case today, day(Date), page(UUID)

    var key: String {
        switch self {
        case .today: "today"
        case .day(let day): "daily." + RoamDate.title(day)
        case .page(let id): id.uuidString
        }
    }
}

struct CaptureDraft: Identifiable, Equatable {
    let id: String
    let title: String
    let text: String
    let target: CaptureDestination?
    let active: Bool
}

struct CaptureEntry: Identifiable, Codable, Equatable {
    var id = UUID()
    var page: UUID
    var block: UUID
    var stamp: Date
}

struct NoteGraph: Identifiable, Codable, Equatable {
    var id = UUID()
    var name: String
    var pages: [OutlinePage] = []
    var recent: [UUID] = []
    var captures: [CaptureEntry] = []
    var visited = Date()
    var drafts: [String: String] = [:]
    var captureDestination: CaptureDestination?
    // Optional for compatibility with saved graphs from before day anchoring.
    var captureDayName: String?

    var available: [OutlinePage] { pages.filter { $0.trashed == nil } }
    func page(_ id: UUID) -> OutlinePage? { pages.first { $0.id == id } }
    func page(named name: String) -> OutlinePage? {
        available.first { $0.title.caseInsensitiveCompare(name.trimmingCharacters(in: .whitespacesAndNewlines)) == .orderedSame }
    }

    @discardableResult
    mutating func ensure(_ title: String, date: Date? = nil) -> UUID {
        let clean = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let value = clean.isEmpty ? "Untitled" : clean
        if let existing = page(named: value) {
            if let date, existing.daily == nil { update(existing.id) { $0.daily = date } }
            return existing.id
        }
        let page = OutlinePage(title: value, daily: date)
        pages.append(page)
        return page.id
    }

    mutating func visit(_ id: UUID) {
        guard let item = page(id), item.trashed == nil else { return }
        recent.removeAll { $0 == id }
        recent.insert(id, at: 0)
        recent = Array(recent.prefix(40))
        visited = Date()
    }

    mutating func update(_ id: UUID, _ operation: (inout OutlinePage) -> Void) {
        guard let i = pages.firstIndex(where: { $0.id == id }) else { return }
        operation(&pages[i])
        pages[i].modified = Date()
    }

    mutating func indexLinks(on id: UUID) {
        guard let item = page(id) else { return }
        for target in item.blocks.flatMap(\.links) where !target.isEmpty {
            if page(named: target) == nil { ensure(target) }
        }
    }

    mutating func rename(_ id: UUID, to proposed: String) -> Bool {
        let newName = proposed.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let old = page(id), !newName.isEmpty, old.daily == nil else { return false }
        if let existing = page(named: newName), existing.id != id { return false }
        update(id) { $0.title = newName }
        for i in pages.indices {
            for j in pages[i].blocks.indices { pages[i].blocks[j].renameLinks(from: old.title, to: newName) }
        }
        return true
    }

    func search(_ includes: (OutlineBlock) -> Bool) -> [RoamHit] {
        available.flatMap { page in
            page.blocks.filter(includes).map { RoamHit(page: page.id, title: page.title, block: $0) }
        }
    }

    @discardableResult
    mutating func changeTask(_ block: UUID, on page: UUID, to state: OutlineTaskState) -> Bool {
        guard let item = self.page(page), item.trashed == nil,
              let index = item.index(block), item.blocks[index].task != state else { return false }
        update(page) { $0.blocks[index].setTask(state) }
        indexLinks(on: page)
        return true
    }

    func backlinks(to id: UUID) -> [RoamHit] {
        guard let item = page(id) else { return [] }
        let ids = Set(item.blocks.map(\.uid))
        return search { block in
            block.tokens.contains { token in
                if token.kind == .block { return ids.contains(token.text) }
                return token.text.caseInsensitiveCompare(item.title) == .orderedSame
            }
        }.filter { $0.page != id }
    }

    func unlinked(to id: UUID) -> [RoamHit] { plainMentions(of: id) }

    @discardableResult
    mutating func mergePrevious(_ id: UUID, on pageID: UUID) -> UUID? {
        guard let page = page(pageID), let i = page.index(id),
              let previous = page.previousSibling(of: id), let j = page.index(previous) else { return nil }
        let old = page.blocks[i].reference
        let new = page.blocks[j].reference
        update(pageID) { $0.mergePrevious(id) }
        for p in pages.indices {
            for b in pages[p].blocks.indices where pages[p].blocks[b].text.contains(old) {
                pages[p].blocks[b].text = pages[p].blocks[b].text.replacingOccurrences(of: old, with: new)
            }
        }
        for i in captures.indices where captures[i].block == id { captures[i].block = previous }
        return previous
    }

    func canRestore(_ removed: RemovedBranch) -> Bool {
        guard let source = page(removed.page), source.trashed == nil else { return false }
        let uids = Set(removed.rows.map(\.uid))
        return !pages.contains { $0.blocks.contains { uids.contains($0.uid) } }
    }

    func resolve(_ uid: String) -> RoamHit? {
        for page in available {
            if let block = page.blocks.first(where: { $0.uid == uid }) { return .init(page: page.id, title: page.title, block: block) }
        }
        return nil
    }

    mutating func relocate(_ block: UUID, from source: UUID, to target: UUID) {
        guard source != target, let destination = page(target), destination.trashed == nil else { return }
        var branch: [OutlineBlock] = []
        update(source) { branch = $0.take(block) }
        let ids = Set(branch.map(\.id))
        update(target) { $0.blocks.append(contentsOf: branch) }
        for i in captures.indices where ids.contains(captures[i].block) { captures[i].page = target }
    }

    func captureTarget(in calendar: Calendar) -> CaptureDestination {
        let stored = captureDestination ?? .today
        guard case .day(let date) = stored, let anchor = captureDayName,
              RoamDate.title(date, calendar: calendar) != anchor,
              let local = RoamDate.date(named: anchor, calendar: calendar) else { return stored }
        return .day(local)
    }

    var captureTarget: CaptureDestination { captureTarget(in: .current) }

    /// Resolve by stable page identity when chosen, even when a title changes
    /// between opening the picker and sending a note.
    func capturePages(matching query: String) -> [OutlinePage] {
        let words = query.split(whereSeparator: \.isWhitespace).map(String.init)
        return available.filter { page in
            words.allSatisfy { page.title.localizedCaseInsensitiveContains($0) }
        }.sorted { lhs, rhs in
            if lhs.modified != rhs.modified { return lhs.modified > rhs.modified }
            return lhs.title.localizedStandardCompare(rhs.title) == .orderedAscending
        }
    }

    func hasDraft(at target: CaptureDestination) -> Bool {
        !drafts[target.key, default: ""].isEmpty
    }

    var savedCaptureDrafts: [CaptureDraft] {
        let activeKey = captureTarget.key
        let pagesByID = Dictionary(pages.map { ($0.id.uuidString, $0) }, uniquingKeysWith: { first, _ in first })
        return drafts.compactMap { key, text -> CaptureDraft? in
            guard !text.isEmpty else { return nil }
            let title: String
            let destination: CaptureDestination?
            if key == "today" {
                title = "Today"
                destination = .today
            } else if key.hasPrefix("daily."), let date = RoamDate.date(named: String(key.dropFirst(6))) {
                title = RoamDate.title(date)
                destination = .day(date)
            } else if key.hasPrefix("recovered.") {
                title = "Recovered draft"
                destination = nil
            } else if let page = pagesByID[key] {
                title = page.trashed == nil ? page.title : page.title + " (Trash)"
                destination = page.trashed == nil ? .page(page.id) : nil
            } else {
                title = "Unavailable page"
                destination = nil
            }
            return CaptureDraft(id: key, title: title, text: text, target: destination, active: activeKey == key)
        }.sorted {
            if $0.active != $1.active { return $0.active }
            if $0.title == $1.title { return $0.id < $1.id }
            return $0.title.localizedStandardCompare($1.title) == .orderedAscending
        }
    }

    /// Switching from the draft list never carries text between destinations.
    /// An inaccessible draft can be moved to Today only by explicit request.
    @discardableResult
    mutating func resumeCapture(_ key: String, recoverToToday: Bool = false) -> Bool {
        guard let item = savedCaptureDrafts.first(where: { $0.id == key }) else { return false }
        if let target = item.target { return selectCapture(target, carryDraft: false) }
        guard recoverToToday, drafts["today", default: ""].isEmpty else { return false }
        drafts[key] = nil
        drafts["today"] = item.text
        return selectCapture(.today, carryDraft: false)
    }

    /// An undo collision leaves the newer text untouched. Exchanging the two
    /// drafts is explicit and preserves a recovery slot for the outgoing text.
    @discardableResult
    mutating func exchangeWithToday(_ key: String) -> Bool {
        guard key.hasPrefix("recovered."), let other = drafts[key], !other.isEmpty,
              let today = drafts["today"], !today.isEmpty else { return false }
        drafts[key] = today
        drafts["today"] = other
        return selectCapture(.today, carryDraft: false)
    }

    var captureDraft: String { drafts[captureTarget.key] ?? "" }

    mutating func setCaptureDraft(_ text: String, for target: CaptureDestination) {
        guard captureTarget == target else { return }
        if case .day(let date) = target { captureDayName = RoamDate.title(date) }
        drafts[target.key] = text.isEmpty ? nil : text
    }

    /// Move a draft only inside this graph. An existing destination draft wins until
    /// the user chooses to open it and leave the outgoing draft where it is.
    @discardableResult
    mutating func selectCapture(_ target: CaptureDestination, carryDraft: Bool = true) -> Bool {
        if case .page(let id) = target, !available.contains(where: { $0.id == id }) { return false }
        if carryDraft && target.key != captureTarget.key && !captureDraft.isEmpty {
            guard !hasDraft(at: target) else { return false }
            let previous = captureTarget.key
            drafts[target.key] = drafts[previous]
            drafts[previous] = nil
        }
        captureDestination = target
        if case .day(let date) = target { captureDayName = RoamDate.title(date) }
        else { captureDayName = nil }
        return true
    }

    /// Validate the draft again inside the write transaction. Two Send gestures that
    /// arrive before SwiftUI refreshes can consume a given draft only once.
    @discardableResult
    mutating func sendCapture(_ expected: String, to target: CaptureDestination, at now: Date) -> UUID? {
        guard captureTarget == target, captureDraft == expected,
              !expected.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }
        let destination: UUID
        switch target {
        case .today: destination = ensure(RoamDate.title(now), date: now)
        case .day(let date): destination = ensure(RoamDate.title(date), date: date)
        case .page(let id): destination = id
        }
        guard let first = capture(expected, into: destination, at: now) else { return nil }
        drafts[target.key] = nil
        return first
    }

    @discardableResult
    mutating func capture(_ text: String, into page: UUID, at now: Date = Date()) -> UUID? {
        guard let destination = self.page(page), destination.trashed == nil else { return nil }
        var children: [OutlineBlock] = []
        for line in text.split(whereSeparator: \.isNewline) {
            let body = String(line).trimmingCharacters(in: .whitespaces)
            guard !body.isEmpty else { continue }
            let margin = line.prefix { $0 == " " || $0 == "\t" }
            let width = margin.reduce(0) { $0 + ($1 == "\t" ? 2 : 1) }
            let level = min(1 + width / 2, (children.last?.level ?? 0) + 1)
            children.append(OutlineBlock(text: body, level: level))
        }
        guard let first = children.first?.id else { return nil }
        let date = RoamDate.title(now)
        ensure(date, date: now)
        update(page) { target in
            target.append("[[\(date)]] at \(RoamDate.time(now))")
            target.blocks.append(contentsOf: children)
        }
        captures.insert(.init(page: page, block: first, stamp: now), at: 0)
        captures = Array(captures.prefix(100))
        indexLinks(on: page)
        return first
    }

    static func example() -> Self {
        var graph = Self(name: "Serena_Cearra")
        let seed = graph.ensure("Field Notes")
        graph.update(seed) { page in
            let root = page.append("Questions for the [[Reading Group]]")
            page.append("What changes when we write by hand? #research", after: root, child: true)
            page.append("{{[[TODO]]}} Bring the library books")
            page.append("Compare editions with Mira")
        }
        graph.indexLinks(on: seed)
        let reading = graph.ensure("Reading Group")
        graph.update(reading) { page in
            page.pinned = true
            page.append("Review [[Field Notes]] before Thursday.")
            page.append("Discuss new research on memory.")
        }
        graph.visit(seed)
        return graph
    }
}

/// Outline changes are undoable. Navigation, graph renames and typing a
/// Quick Capture draft can happen between those changes, outside page history.
struct GraphHistoryFrame {
    private let snapshot: NoteGraph
    private let expected: [String: String]
    private let draftKeys: Set<String>

    init(restoring snapshot: NoteGraph, replacing graph: NoteGraph) {
        self.snapshot = snapshot
        expected = graph.drafts
        draftKeys = Set(snapshot.drafts.keys).union(graph.drafts.keys).filter {
            snapshot.drafts[$0] != graph.drafts[$0]
        }
    }

    func applying(to graph: NoteGraph) -> NoteGraph {
        guard snapshot.id == graph.id else { return graph }
        var restored = snapshot
        restored.name = graph.name
        restored.visited = graph.visited
        restored.recent = graph.recent.filter { snapshot.page($0) != nil }
        restored.captureDestination = graph.captureDestination
        restored.captureDayName = graph.captureDayName
        if case .page(let id) = graph.captureDestination, restored.page(id) == nil {
            restored.captureDestination = nil
            restored.captureDayName = nil
        }
        restored.drafts = graph.drafts
        for key in draftKeys {
            if graph.drafts[key] == expected[key] {
                restored.drafts[key] = snapshot.drafts[key]
            } else if let text = snapshot.drafts[key], !text.isEmpty, text != graph.drafts[key] {
                // Undoing Send cannot overwrite a new note at that destination.
                restored.drafts["recovered." + UUID().uuidString] = text
            }
        }
        return restored
    }
}

struct RoamLibrary: Codable, Equatable {
    var graphs: [NoteGraph]
    var current: UUID
    var brackets = true
    var fontSize = 15.0
    var appearance = "System"

    init(graph: NoteGraph) {
        self.graphs = [graph]
        self.current = graph.id
    }

    var graph: NoteGraph { graphs.first { $0.id == current } ?? graphs[0] }

    mutating func mutate(_ id: UUID? = nil, _ operation: (inout NoteGraph) -> Void) {
        guard let index = graphs.firstIndex(where: { $0.id == (id ?? current) }) else { return }
        operation(&graphs[index])
    }

    @discardableResult
    mutating func create(_ input: String) -> UUID? {
        let name = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty, !graphs.contains(where: { $0.name.caseInsensitiveCompare(name) == .orderedSame }) else { return nil }
        let graph = NoteGraph(name: name)
        graphs.append(graph)
        current = graph.id
        return graph.id
    }
}

struct RoamDisk {
    let url: URL
    static func library(_ sampleID: UUID?) throws -> Self {
        let support = try FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask,
                                                  appropriateFor: nil, create: true)
        let path = sampleID.map { "UITests/" + $0.uuidString } ?? "Local"
        return Self(url: support.appendingPathComponent("OpenRoam/" + path + "/graphs.json"))
    }

    func open(sample: Bool) throws -> RoamLibrary {
        if !FileManager.default.fileExists(atPath: url.path) {
            let book = RoamLibrary(graph: sample ? .example() : NoteGraph(name: "My Notes"))
            try save(book)
            return book
        }
        let library = try JSONDecoder().decode(RoamLibrary.self, from: Data(contentsOf: url))
        guard !library.graphs.isEmpty else { throw CocoaError(.fileReadCorruptFile) }
        return library
    }

    func save(_ library: RoamLibrary) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try JSONEncoder().encode(library).write(to: url, options: .atomic)
    }
}
