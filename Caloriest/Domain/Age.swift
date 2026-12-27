import Foundation

nonisolated enum Age {

    static func years(bornOn birth: Date, on day: CalendarDay, calendar: Calendar = AppCalendar.shared) -> Int? {
        guard let date = day.date(in: calendar) else { return nil }
        return calendar.dateComponents([.year], from: birth, to: date).year
    }
}
