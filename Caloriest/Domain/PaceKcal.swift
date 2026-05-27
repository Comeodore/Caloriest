import CaloriestShared
import Foundation

nonisolated enum PaceKcal {

    static let kcalPerKg: Double = 7700.0

    static func dailyTargetKcal(
        tdee: Double,
        goal: Goal,
        paceFraction: Double,
        sex: Sex
    ) -> Int {
        let raw = dailyTargetRawKcal(
            tdee: tdee,
            goal: goal,
            paceFraction: paceFraction
        )
        let floor = KcalFloor.effective(for: sex, tdee: tdee)
        return max(raw, floor)
    }

    static func dailyTargetRawKcal(
        tdee: Double,
        goal: Goal,
        paceFraction: Double
    ) -> Int {
        let raw: Double = switch goal {
        case .maintain: tdee
        case .lose: tdee * (1.0 - paceFraction)
        case .gain: tdee * (1.0 + paceFraction)
        }
        return Int((raw / 10.0).rounded()) * 10
    }

    static func pacePerWeekKg(fraction: Double, tdee: Double) -> Double {
        fraction * tdee * 7.0 / kcalPerKg
    }
}
