import Foundation

nonisolated enum AppCalendar {

    static var shared: Calendar {
        calendar(in: .current)
    }

    static func calendar(in timeZone: TimeZone) -> Calendar {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = timeZone
        cal.firstWeekday = 2
        cal.minimumDaysInFirstWeek = 4
        return cal
    }
}
