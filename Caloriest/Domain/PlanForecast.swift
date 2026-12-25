import Foundation

nonisolated struct PlanForecast: Equatable {

    static let negligibleKgPerWeek: Double = 0.02

    let kgPerWeek: Double
    let weeksToTarget: Double?

    init?(dailyKcal: Int?, tdee: Double?, currentKg: Double?, targetKg: Double?) {
        guard let dailyKcal, let tdee, tdee > 0 else { return nil }
        kgPerWeek = (Double(dailyKcal) - tdee) * 7 / PaceKcal.kcalPerKg
        guard let currentKg, let targetKg, abs(kgPerWeek) >= Self.negligibleKgPerWeek else {
            weeksToTarget = nil
            return
        }
        let weeks = (targetKg - currentKg) / kgPerWeek
        weeksToTarget = weeks > 0 ? weeks : nil
    }

    func targetDay(from today: CalendarDay) -> CalendarDay? {
        weeksToTarget.map { today.adding(days: Int(($0 * 7).rounded(.up))) }
    }
}

extension PlanForecast {

    private static let exactDayWeeks: Double = 8
    private static let longestWeeks: Double = 260
    private static let smallestShownKgPerWeek: Double = 0.05

    func leads(towards goal: Goal) -> Bool {
        switch goal {
        case .lose: kgPerWeek < 0
        case .gain: kgPerWeek > 0
        case .maintain: false
        }
    }

    func paceText(for goal: Goal) -> String {
        let amount = abs(kgPerWeek).formatted(.number.precision(.fractionLength(1)))
        let isVisible = abs(kgPerWeek) >= Self.smallestShownKgPerWeek
        if leads(towards: goal) {
            return isVisible
                ? String(localized: "About \(amount)\u{00A0}kg a week")
                : String(localized: "Less than \(Quantity.kilograms(0.1)) a week")
        }
        guard isVisible else {
            return String(localized: "Your weight would hardly change")
        }
        return kgPerWeek > 0
            ? String(localized: "You would gain about \(amount)\u{00A0}kg a week")
            : String(localized: "You would lose about \(amount)\u{00A0}kg a week")
    }

    func arrivalMonth(from today: CalendarDay) -> String? {
        guard let weeksToTarget, weeksToTarget <= Self.longestWeeks,
              let date = targetDay(from: today)?.date() else { return nil }
        return weeksToTarget <= Self.exactDayWeeks
            ? date.formatted(.dateTime.day().month(.wide))
            : date.formatted(.dateTime.month(.wide).year())
    }

    func arrivalText(targetKg: Double, from today: CalendarDay) -> String? {
        arrivalMonth(from: today).map {
            String(localized: "You would reach \(Quantity.kilograms(targetKg)) around \($0)")
        }
    }
}
