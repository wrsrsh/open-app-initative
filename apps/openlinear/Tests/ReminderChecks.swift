import Foundation

@main enum ReminderChecks {
    static func main() throws {
        let calendar = Calendar.current
        for month in [3, 11] {
            let date = calendar.date(from: DateComponents(year: 2026, month: month, day: month == 3 ? 7 : 1,
                                                        hour: 0, minute: 45))!
            let next = ReminderPreset.tomorrow.date(after: date, calendar: calendar)
            precondition(calendar.component(.hour, from: next) == 9)
            precondition(calendar.component(.minute, from: next) == 0)
            precondition(calendar.isDate(next, inSameDayAs: calendar.date(byAdding: .day, value: 1, to: date)!))
            precondition(ReminderPreset.hour.date(after: date, calendar: calendar) == date + 3600)
            let week = ReminderPreset.week.date(after: date, calendar: calendar)
            precondition(calendar.dateComponents([.day], from: date, to: week).day == 7)
        }

        let now = Date(timeIntervalSince1970: 1_780_000_000)
        var workspace = LinearWorkspace.example(now: now)
        let issue = workspace.issues[0].id, other = workspace.issues[1].id
        let original = workspace.inbox
        precondition(!workspace.setReminder(for: UUID(), on: now + 60, now: now))
        precondition(!workspace.setReminder(for: issue, on: now - 60, now: now))
        precondition(!workspace.setReminder(for: issue, on: nil, now: now))
        precondition(workspace.inbox == original)
        precondition(workspace.setReminder(for: issue, on: now + 3600, now: now))
        let pending = workspace.reminder(for: issue, at: now)!
        precondition(pending.priority && !pending.read && pending.isReminder)
        precondition(workspace.notifications(at: now, snoozed: true).contains(pending))
        precondition(!workspace.notifications(at: now).contains(pending))
        precondition(workspace.setReminder(for: other, on: now + 5000, now: now))
        precondition(workspace.setReminder(for: issue, on: now + 7200, now: now))
        let updated = workspace.reminder(for: issue, at: now)!
        precondition(updated.id == pending.id && updated.snoozed == now + 7200)
        precondition(workspace.inbox.count == original.count + 2)
        precondition(!workspace.setReminder(for: issue, on: now, now: now))
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let disk = LinearDisk(url: folder.appendingPathComponent("example.json"))
        try disk.save(workspace)
        workspace = try disk.read()!
        precondition(workspace.reminder(for: issue, at: now) == updated)
        precondition(workspace.notifications(at: now + 7200).contains(updated))
        precondition(workspace.reminder(for: issue, at: now + 7200) == nil)
        workspace.archiveIssue(issue, now: now)
        precondition(workspace.reminder(for: issue, at: now) == nil)
        precondition(!workspace.setReminder(for: issue, on: now + 100, now: now))
        workspace.restore(issue)
        precondition(workspace.setReminder(for: issue, on: nil, now: now))
        precondition(workspace.reminder(for: issue, at: now) == nil)
        precondition(workspace.reminder(for: other, at: now) != nil)

        let comment = InboxEntry(issue: issue, actor: "mira", summary: "Reminder", priority: true,
                                 snoozed: now + 100, created: now - 60)
        let legacy = InboxEntry(issue: issue, actor: workspace.me, summary: "Reminder", priority: true,
                                snoozed: now + 120, created: now + 120)
        let duplicate = InboxEntry(issue: issue, actor: workspace.me, summary: "Reminder", priority: true,
                                   snoozed: now + 600, created: now + 600)
        workspace.inbox += [duplicate, comment, legacy]
        try disk.save(workspace)
        workspace = try disk.read()!
        precondition(workspace.reminder(for: issue, at: now)?.id == legacy.id)
        precondition(workspace.setReminder(for: issue, on: now + 900, now: now))
        precondition(workspace.inbox.contains(comment))
        precondition(workspace.inbox.filter { $0.isReminder && $0.issue == issue }.count == 1)
        precondition(workspace.setReminder(for: issue, on: now + 1200, now: now + 901))
        precondition(workspace.setReminder(for: issue, on: nil, now: now + 901))
        precondition(workspace.notifications(at: now + 901).contains { $0.id == legacy.id })
        print("Reminder checks passed for regional presets, due delivery, edits, removal, archive and legacy persistence.")
    }
}
