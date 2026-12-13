import Foundation

@main
enum SleepWindowTests {
    static func main() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Los_Angeles")!
        func span(_ day: Int, _ hour: Int, _ minutes: Int, _ length: Int) -> DateInterval {
            let date = calendar.date(from: DateComponents(year: 2026, month: 3, day: day, hour: hour, minute: minutes))!
            return DateInterval(start: date, duration: Double(length * 60))
        }
        func check(_ intervals: [DateInterval], _ expected: Int?, _ test: String) {
            let result = SleepWindow.reminderMinute(intervals, calendar: calendar)
            precondition(result == expected, "\(test) got \(String(describing: result))")
            print("OK", test)
        }
        check([], nil, "No readings")
        check([span(2, 15, 0, 75), span(2, 15, 0, 75)], nil, "Overlaps never double count")
        check([span(2, 23, 0, 60), span(2, 23, 50, 40)], 1350, "Overlapping stage intervals")
        check([span(3, 0, 10, 50), span(2, 23, 0, 45)], 1350, "Short awakening and unsorted data")
        check([span(3, 0, 9, 180), span(3, 13, 0, 125), span(3, 22, 30, 400)], 1370, "Longest per night")
        check([span(2, 23, 50, 390), span(4, 0, 10, 420)], 1410, "Median across midnight")
        check([span(2, 23, 58, 390), span(4, 0, 20, 350), span(4, 16, 0, 238)], 1410, "Outlier night")
        check([span(7, 23, 45, 480), span(8, 23, 45, 460)], 1395, "Local times across daylight saving")
        check([span(10, 1, 1, 277)], 30, "Next-day reminder rounded to five minutes")
    }
}
