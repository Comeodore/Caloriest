import Foundation

nonisolated enum WeightRange: String, CaseIterable, Identifiable {

    case week
    case month
    case sixMonths
    case year
    case all

    static let domainPaddingFraction: Double = 0.02
    static let minimumDomainPadding: TimeInterval = 129_600
    static let trailingHugMinimumCount: Int = 3

    var id: String {
        rawValue
    }

    var title: String {
        switch self {
        case .week: "W"
        case .month: "M"
        case .sixMonths: "6M"
        case .year: "Y"
        case .all: "All"
        }
    }

    var spanLabel: String {
        switch self {
        case .week: "past week"
        case .month: "past month"
        case .sixMonths: "past 6 months"
        case .year: "past year"
        case .all: "all time"
        }
    }

    var usesMonthAxis: Bool {
        switch self {
        case .week, .month: false
        case .sixMonths, .year, .all: true
        }
    }

    func start(from now: Date) -> Date? {
        let calendar = AppCalendar.shared
        let today = calendar.startOfDay(for: now)
        switch self {
        case .week: return calendar.date(byAdding: .day, value: -6, to: today)
        case .month: return calendar.date(byAdding: .month, value: -1, to: today)
        case .sixMonths: return calendar.date(byAdding: .month, value: -6, to: today)
        case .year: return calendar.date(byAdding: .year, value: -1, to: today)
        case .all: return nil
        }
    }

    func visible(in sortedSamples: [WeightSample], now: Date) -> [WeightSample] {
        guard let start = start(from: now) else { return sortedSamples }
        return sortedSamples.filter { $0.date >= start }
    }

    func domain(visible sortedVisible: [WeightSample], now: Date) -> ClosedRange<Date> {
        let calendar = AppCalendar.shared
        let today = calendar.startOfDay(for: now)
        let lower = sortedVisible.first?.date ?? start(from: now) ?? today
        let upper = max(sortedVisible.last?.date ?? today, lower)
        let span = upper.timeIntervalSince(lower)
        let proportional = span * Self.domainPaddingFraction
        let floored = max(proportional, Self.minimumDomainPadding)
        let hugsTrailingEdge = sortedVisible.count >= Self.trailingHugMinimumCount
        let trailing = hugsTrailingEdge ? proportional : floored
        return lower.addingTimeInterval(-floored)...upper.addingTimeInterval(trailing)
    }
}
