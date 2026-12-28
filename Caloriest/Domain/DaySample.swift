import Foundation

nonisolated struct DaySample: Equatable, Identifiable {

    let day: CalendarDay
    let value: Double
    let date: Date

    init?(day: CalendarDay, value: Double, calendar: Calendar = AppCalendar.shared) {
        let components = DateComponents(year: day.year, month: day.month, day: day.day)
        guard let date = calendar.date(from: components) else { return nil }
        self.day = day
        self.value = value
        self.date = date
    }

    var id: String {
        day.iso
    }
}

nonisolated extension BidirectionalCollection where Element == DaySample {

    var change: Double? {
        guard count >= 2, let first, let last else { return nil }
        return last.value - first.value
    }
}
