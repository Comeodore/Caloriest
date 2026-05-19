import Foundation

nonisolated enum PaceKcal {

    static let kcalPerKg: Double = 7_700.0

    static func dailyTargetKcal(
        tdee: Double,
        goal: Goal,
        pacePerWeekKg: Double,
        sex: Sex
    ) -> Int {
        let raw = dailyTargetRawKcal(
            tdee: tdee,
            goal: goal,
            pacePerWeekKg: pacePerWeekKg
        )
        let floor = KcalFloor.effective(for: sex, tdee: tdee)
        return max(raw, floor)
    }

    static func dailyTargetRawKcal(
        tdee: Double,
        goal: Goal,
        pacePerWeekKg: Double
    ) -> Int {
        let dailyDelta: Double
        switch goal {
        case .maintain: dailyDelta = 0
        case .lose:     dailyDelta = -kcalPerKg * pacePerWeekKg / 7.0
        case .gain:     dailyDelta = kcalPerKg * pacePerWeekKg / 7.0
        }
        let raw = tdee + dailyDelta
        return Int((raw / 10.0).rounded()) * 10
    }
}
