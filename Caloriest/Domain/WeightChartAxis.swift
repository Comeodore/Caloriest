import Foundation

nonisolated struct WeightChartAxis: Equatable {

    enum Unit: Equatable {
        case day
        case month
    }

    private static let maxLabels: Double = 5
    private static let longestDaySpan: Double = 62
    private static let daySteps: [Int] = [1, 2, 7, 14]
    private static let monthSteps: [Int] = [1, 2, 3, 6, 12, 24, 60]
    private static let averageMonth: Double = 30.44
    private static let edgeFraction: Double = 0.10

    let unit: Unit
    let labels: [Date]
    let showsYear: Bool

    init(domain: ClosedRange<Date>, calendar: Calendar = AppCalendar.shared) {
        let span = domain.upperBound.timeIntervalSince(domain.lowerBound)
        let margin = span * Self.edgeFraction
        let inside = domain.lowerBound.addingTimeInterval(margin)...domain.upperBound.addingTimeInterval(-margin)
        let days = span / 86400
        if days <= Self.longestDaySpan {
            unit = .day
            showsYear = false
            labels = Self.days(in: inside, from: domain.lowerBound, span: days, calendar: calendar)
        } else {
            unit = .month
            let years = [domain.lowerBound, domain.upperBound].map { calendar.component(.year, from: $0) }
            showsYear = years.first != years.last
            labels = Self.months(in: inside, from: domain.lowerBound, span: days / Self.averageMonth, calendar: calendar)
        }
    }

    private static func step(_ steps: [Int], for span: Double) -> Int {
        steps.first { span / Double($0) <= maxLabels } ?? steps[steps.count - 1]
    }

    private static func days(
        in inside: ClosedRange<Date>,
        from start: Date,
        span: Double,
        calendar: Calendar
    ) -> [Date] {
        let first = calendar.startOfDay(for: start)
        let step = step(daySteps, for: span)
        return stride(from: 0, through: Int(span) + 1, by: step)
            .compactMap { calendar.date(byAdding: .day, value: $0, to: first) }
            .filter(inside.contains)
    }

    private static func months(
        in inside: ClosedRange<Date>,
        from start: Date,
        span: Double,
        calendar: Calendar
    ) -> [Date] {
        guard let first = calendar.dateInterval(of: .month, for: start)?.start else { return [] }
        let step = step(monthSteps, for: span)
        return (0...Int(span) + 2)
            .compactMap { calendar.date(byAdding: .month, value: $0, to: first) }
            .filter { date in
                let parts = calendar.dateComponents([.year, .month], from: date)
                return ((parts.year ?? 0) * 12 + (parts.month ?? 1) - 1).isMultiple(of: step)
            }
            .filter(inside.contains)
    }
}
