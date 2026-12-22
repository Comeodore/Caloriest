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
    static let coveredGapFraction: Double = 0.10
    static let coveredGapDays: Double = 1

    var id: String {
        rawValue
    }

    var title: String {
        switch self {
        case .week: String(localized: "W", comment: "One letter for a week")
        case .month: String(localized: "M", comment: "One letter for a month")
        case .sixMonths: String(localized: "6M", comment: "Six months, as short as possible")
        case .year: String(localized: "Y", comment: "One letter for a year")
        case .all: String(localized: "All")
        }
    }

    func changeText(_ change: String) -> String {
        switch self {
        case .week: String(localized: "\(change) past week")
        case .month: String(localized: "\(change) past month")
        case .sixMonths: String(localized: "\(change) past 6 months")
        case .year: String(localized: "\(change) past year")
        case .all: String(localized: "\(change) all time")
        }
    }

    var noChangeText: String {
        switch self {
        case .week: String(localized: "No change past week")
        case .month: String(localized: "No change past month")
        case .sixMonths: String(localized: "No change past 6 months")
        case .year: String(localized: "No change past year")
        case .all: String(localized: "No change all time")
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

    func isCovered(from first: Date, now: Date) -> Bool {
        guard let start = start(from: now) else { return true }
        let gap = first.timeIntervalSince(start) / 86400
        let window = now.timeIntervalSince(start) / 86400
        return gap <= max(Self.coveredGapDays, window * Self.coveredGapFraction)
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
