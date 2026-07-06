import CaloriestShared
import Foundation

nonisolated enum DailyTarget {

    struct Inputs: Equatable {
        let sex: Sex
        let weightKg: Double
        let heightCm: Double
        let age: Int
        let activity: ActivityLevel
        let goal: Goal
        let deficitPct: Double?
    }

    static func kcal(_ inputs: Inputs) -> Int {
        let bmr = BMR.mifflinStJeor(
            sex: inputs.sex,
            kg: inputs.weightKg,
            cm: inputs.heightCm,
            age: inputs.age
        )
        let tdee = TDEE.tdee(bmr: bmr, activity: inputs.activity)
        let paceFraction = abs(inputs.deficitPct ?? 0)
        return PaceKcal.dailyTargetKcal(
            tdee: tdee,
            goal: inputs.goal,
            paceFraction: paceFraction,
            sex: inputs.sex
        )
    }

    static func maintenanceKcal(_ inputs: Inputs) -> Int {
        let bmr = BMR.mifflinStJeor(
            sex: inputs.sex,
            kg: inputs.weightKg,
            cm: inputs.heightCm,
            age: inputs.age
        )
        let tdee = TDEE.tdee(bmr: bmr, activity: inputs.activity)
        return Int((tdee / 10.0).rounded()) * 10
    }
}
