import Foundation

nonisolated enum RelativeDayLabel: Equatable {

    case today
    case yesterday
    case tomorrow

    var title: String {
        switch self {
        case .today: String(localized: "Today")
        case .yesterday: String(localized: "Yesterday")
        case .tomorrow: String(localized: "Tomorrow")
        }
    }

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

nonisolated extension CalendarDay {

    func title(relativeTo today: CalendarDay, format: String = "EEE, d MMMM") -> String {
        RelativeDayLabel.of(self, relativeTo: today)?.title ?? AppCalendar.formatted(self, format: format)
    }

    func shortDateFormat(relativeTo today: CalendarDay) -> String {
        year == today.year ? "d MMM" : "d MMM yyyy"
    }

    func rowTitle(relativeTo today: CalendarDay) -> String {
        title(relativeTo: today, format: year == today.year ? "EEE, d MMM" : "d MMM yyyy")
    }

    func titleWithDate(relativeTo today: CalendarDay) -> String {
        let date = AppCalendar.formatted(self, format: shortDateFormat(relativeTo: today))
        return RelativeDayLabel.of(self, relativeTo: today).map { "\($0.title) · \(date)" } ?? date
    }
}
