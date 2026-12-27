import Foundation

nonisolated struct WeightSample: Equatable, Identifiable {

    let day: CalendarDay
    let kg: Double
    let date: Date

    init?(day: CalendarDay, kg: Double, calendar: Calendar = AppCalendar.shared) {
        let components = DateComponents(year: day.year, month: day.month, day: day.day)
        guard let date = calendar.date(from: components) else { return nil }
        self.day = day
        self.kg = kg
        self.date = date
    }

    var id: String {
        day.iso
    }
}
