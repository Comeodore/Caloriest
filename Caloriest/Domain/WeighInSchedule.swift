import Foundation

nonisolated enum WeighInSchedule {

    static let identifierPrefix = "weighin."
    static let repeatingIdentifier = "weighin.repeating"
    static let prescheduleLimit = 30
    static let monthlyRepeatingDayLimit = 28

    static func identifier(for date: Date) -> String {
        let time = AppCalendar.shared.dateComponents([.hour, .minute], from: date)
        let clock = String(format: "%02d%02d", time.hour ?? 0, time.minute ?? 0)
        return identifierPrefix + CalendarDay(date: date, timeZone: .current).iso + "." + clock
    }

    static func triggerComponents(for date: Date) -> DateComponents {
        AppCalendar.shared.dateComponents([.year, .month, .day, .hour, .minute], from: date)
    }

    static func weekday(of day: CalendarDay) -> Int {
        let calendar = AppCalendar.shared
        let components = DateComponents(year: day.year, month: day.month, day: day.day)
        guard let date = calendar.date(from: components) else { return calendar.firstWeekday }
        return calendar.dateComponents([.weekday], from: date).weekday ?? calendar.firstWeekday
    }

    static func repeatingComponents(for reminder: WeighInReminder) -> DateComponents? {
        var components = DateComponents()
        components.hour = reminder.hour
        components.minute = reminder.minute
        switch reminder.cadence {
        case .daily:
            return components
        case let .weekly(day):
            components.weekday = day
            return components
        case .monthly:
            guard reminder.anchorDay.day <= monthlyRepeatingDayLimit else { return nil }
            components.day = reminder.anchorDay.day
            return components
        case let .everyDays(count):
            guard count == 1 else { return nil }
            return components
        case let .everyWeeks(count):
            guard count == 1 else { return nil }
            components.weekday = weekday(of: reminder.anchorDay)
            return components
        }
    }

    static func usesRepeatingTrigger(_ reminder: WeighInReminder) -> Bool {
        repeatingComponents(for: reminder) != nil
    }

    static func nextOccurrences(of reminder: WeighInReminder, after date: Date, limit: Int) -> [Date] {
        guard limit > 0 else { return [] }
        let calendar = AppCalendar.shared
        switch reminder.cadence {
        case .daily:
            return matching(timeComponents(of: reminder), after: date, limit: limit, calendar: calendar)
        case let .weekly(day):
            var components = timeComponents(of: reminder)
            components.weekday = day
            return matching(components, after: date, limit: limit, calendar: calendar)
        case .monthly:
            return monthlyOccurrences(reminder, after: date, limit: limit, calendar: calendar)
        case let .everyDays(count):
            return stridedOccurrences(reminder, after: date, limit: limit, stepDays: count, calendar: calendar)
        case let .everyWeeks(count):
            return stridedOccurrences(reminder, after: date, limit: limit, stepDays: count * 7, calendar: calendar)
        }
    }

    static func start(loggedToday: Bool, now: Date = AppClock.now()) -> Date {
        let calendar = AppCalendar.shared
        guard loggedToday,
              let midnight = CalendarDay.today(at: now).adding(days: 1).date(in: calendar),
              let tomorrow = calendar.date(bySettingHour: CalendarDay.startHour, minute: 0, second: 0, of: midnight)
        else { return now }
        return tomorrow.addingTimeInterval(-1)
    }

    static func nextFireDate(of reminder: WeighInReminder, after date: Date = AppClock.now()) -> Date? {
        nextOccurrences(of: reminder, after: date, limit: 1).first
    }

    private static func timeComponents(of reminder: WeighInReminder) -> DateComponents {
        var components = DateComponents()
        components.hour = reminder.hour
        components.minute = reminder.minute
        return components
    }

    private static func anchorDate(_ reminder: WeighInReminder, calendar: Calendar) -> Date? {
        var components = timeComponents(of: reminder)
        components.year = reminder.anchorDay.year
        components.month = reminder.anchorDay.month
        components.day = reminder.anchorDay.day
        return calendar.date(from: components)
    }

    private static func matching(
        _ components: DateComponents,
        after date: Date,
        limit: Int,
        calendar: Calendar
    ) -> [Date] {
        var results: [Date] = []
        calendar.enumerateDates(
            startingAfter: date,
            matching: components,
            matchingPolicy: .nextTime,
            repeatedTimePolicy: .first,
            direction: .forward
        ) { candidate, _, stop in
            if let candidate {
                results.append(candidate)
            }
            if results.count >= limit {
                stop = true
            }
        }
        return results
    }

    private static func stridedOccurrences(
        _ reminder: WeighInReminder,
        after date: Date,
        limit: Int,
        stepDays: Int,
        calendar: Calendar
    ) -> [Date] {
        let step = max(1, stepDays)
        guard let anchor = anchorDate(reminder, calendar: calendar) else { return [] }
        let dayGap = calendar.dateComponents([.day], from: anchor, to: date).day ?? 0
        var index = max(0, Int((Double(dayGap) / Double(step)).rounded(.up)))
        var results: [Date] = []
        var attempts = 0
        while results.count < limit, attempts < limit + 4 {
            attempts += 1
            if let candidate = calendar.date(byAdding: .day, value: index * step, to: anchor), candidate > date {
                results.append(candidate)
            }
            index += 1
        }
        return results
    }

    private static func monthlyOccurrences(
        _ reminder: WeighInReminder,
        after date: Date,
        limit: Int,
        calendar: Calendar
    ) -> [Date] {
        guard var cursor = calendar.date(from: calendar.dateComponents([.year, .month], from: date)) else { return [] }
        var results: [Date] = []
        var attempts = 0
        while results.count < limit, attempts < limit + 4 {
            attempts += 1
            if let occurrence = monthlyOccurrence(reminder, inMonthOf: cursor, calendar: calendar), occurrence > date {
                results.append(occurrence)
            }
            guard let nextMonth = calendar.date(byAdding: .month, value: 1, to: cursor) else { break }
            cursor = nextMonth
        }
        return results
    }

    private static func monthlyOccurrence(
        _ reminder: WeighInReminder,
        inMonthOf month: Date,
        calendar: Calendar
    ) -> Date? {
        guard let dayRange = calendar.range(of: .day, in: .month, for: month) else { return nil }
        var components = calendar.dateComponents([.year, .month], from: month)
        components.day = min(reminder.anchorDay.day, dayRange.count)
        components.hour = reminder.hour
        components.minute = reminder.minute
        return calendar.date(from: components)
    }
}
