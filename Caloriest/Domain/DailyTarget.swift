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
        PaceKcal.dailyTargetKcal(
            tdee: tdee(inputs),
            goal: inputs.goal,
            paceFraction: abs(inputs.deficitPct ?? 0),
            sex: inputs.sex
        )
    }

    static func isRaisedToFloor(_ inputs: Inputs) -> Bool {
        kcal(inputs) != PaceKcal.dailyTargetRawKcal(
            tdee: tdee(inputs),
            goal: inputs.goal,
            paceFraction: abs(inputs.deficitPct ?? 0)
        )
    }

    static func maintenanceKcal(_ inputs: Inputs) -> Int {
        maintenanceKcal(tdee: tdee(inputs))
    }

    static func maintenanceKcal(tdee: Double) -> Int {
        Int((tdee / 10.0).rounded()) * 10
    }

    static func tdee(_ inputs: Inputs) -> Double {
        let bmr = BMR.mifflinStJeor(
            sex: inputs.sex,
            kg: inputs.weightKg,
            cm: inputs.heightCm,
            age: inputs.age
        )
        return TDEE.tdee(bmr: bmr, activity: inputs.activity)
    }
}
