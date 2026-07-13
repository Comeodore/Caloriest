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

    static func formatted(_ day: CalendarDay, format: String) -> String {
        let cal = shared
        let comps = DateComponents(year: day.year, month: day.month, day: day.day)
        guard let date = cal.date(from: comps) else { return day.iso }
        let formatter = DateFormatter()
        formatter.calendar = cal
        formatter.locale = .current
        formatter.timeZone = .current
        formatter.dateFormat = format
        return formatter.string(from: date)
    }
}
