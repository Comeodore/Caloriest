import Foundation

nonisolated struct CalendarDay: Codable, Equatable, Hashable, Comparable {

    static let startHour = 4

    let year: Int
    let month: Int
    let day: Int

    var iso: String {
        String(format: "%04d-%02d-%02d", year, month, day)
    }

    init(date: Date, timeZone: TimeZone) {
        let calendar = AppCalendar.calendar(in: timeZone)
        let components = calendar.dateComponents([.year, .month, .day], from: date)
        self.year = components.year ?? 1970
        self.month = components.month ?? 1
        self.day = components.day ?? 1
    }

    init?(iso: String) {
        let parts = iso.split(separator: "-")
        guard parts.count == 3,
              let y = Int(parts[0]), parts[0].count == 4,
              let m = Int(parts[1]), parts[1].count == 2, (1...12).contains(m),
              let d = Int(parts[2]), parts[2].count == 2, (1...31).contains(d) else { return nil }
        let cal = AppCalendar.calendar(in: TimeZone(secondsFromGMT: 0) ?? .current)
        guard let date = cal.date(from: DateComponents(year: y, month: m, day: d)) else { return nil }
        let roundTrip = cal.dateComponents([.year, .month, .day], from: date)
        guard roundTrip.year == y, roundTrip.month == m, roundTrip.day == d else { return nil }
        self.year = y
        self.month = m
        self.day = d
    }

    init(year: Int, month: Int, day: Int) {
        self.year = year
        self.month = month
        self.day = day
    }

    static func today(at now: Date = AppClock.now(), in timeZone: TimeZone = .current) -> CalendarDay {
        let onTheWall = CalendarDay(date: now, timeZone: timeZone)
        let hour = AppCalendar.calendar(in: timeZone).component(.hour, from: now)
        return hour < startHour ? onTheWall.adding(days: -1) : onTheWall
    }

    func date(in calendar: Calendar = AppCalendar.shared) -> Date? {
        calendar.date(from: DateComponents(year: year, month: month, day: day))
    }

    var week: [CalendarDay] {
        let calendar = AppCalendar.calendar(in: .gmt)
        guard let date = date(in: calendar) else { return [] }
        let daysSinceMonday = (calendar.component(.weekday, from: date) + 5) % 7
        return (0..<7).map { adding(days: $0 - daysSinceMonday) }
    }

    var wholeMonth: ClosedRange<CalendarDay> {
        firstOfMonth()...firstOfMonth(shiftedBy: 1).adding(days: -1)
    }

    var weeksOfMonth: [[CalendarDay]] {
        let month = wholeMonth
        return stride(from: 0, to: 42, by: 7)
            .map { month.lowerBound.adding(days: $0).week }
            .filter { week in week.contains(where: month.contains) }
    }

    func firstOfMonth(shiftedBy months: Int = 0) -> CalendarDay {
        let index = year * 12 + month - 1 + months
        return CalendarDay(year: index / 12, month: index % 12 + 1, day: 1)
    }

    func adding(days: Int) -> CalendarDay {
        let calendar = AppCalendar.calendar(in: .gmt)
        guard let start = date(in: calendar),
              let shifted = calendar.date(byAdding: .day, value: days, to: start) else { return self }
        return CalendarDay(date: shifted, timeZone: .gmt)
    }

    static func < (lhs: CalendarDay, rhs: CalendarDay) -> Bool {
        if lhs.year != rhs.year { return lhs.year < rhs.year }
        if lhs.month != rhs.month { return lhs.month < rhs.month }
        return lhs.day < rhs.day
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let iso = try container.decode(String.self)
        guard let parsed = CalendarDay(iso: iso) else {
            throw DecodingError.dataCorruptedError(
                in: container,
                debugDescription: "Invalid CalendarDay ISO string: \(iso)"
            )
        }
        self = parsed
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(iso)
    }
}
