import Foundation

nonisolated enum RelativeDayLabel: Equatable {

    case today
    case yesterday
    case tomorrow

    static func of(_ day: CalendarDay, relativeTo reference: CalendarDay) -> RelativeDayLabel? {
        guard let offset = dayOffset(from: reference, to: day) else { return nil }
        switch offset {
        case 0: return .today
        case -1: return .yesterday
        case 1: return .tomorrow
        default: return nil
        }
    }

    private static func dayOffset(from reference: CalendarDay, to day: CalendarDay) -> Int? {
        let calendar = AppCalendar.shared
        let referenceComponents = DateComponents(year: reference.year, month: reference.month, day: reference.day)
        let dayComponents = DateComponents(year: day.year, month: day.month, day: day.day)
        guard let referenceDate = calendar.date(from: referenceComponents),
              let dayDate = calendar.date(from: dayComponents) else { return nil }
        return calendar.dateComponents([.day], from: referenceDate, to: dayDate).day
    }
}
