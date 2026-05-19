import Foundation

struct DailyTargets: Equatable, Sendable {

    let kcal: Double

    let macros: MacroGrams

    static let unknown = DailyTargets(
        kcal: 0,
        macros: MacroGrams(protein: 0, fat: 0, carbs: 0)
    )

    static func compute(
        sex: Sex,
        currentWeightKg: Double,
        heightCm: Double,
        ageYears: Int,
        activity: ActivityLevel,
        deficitPct: Double,
        split: MacroSplit
    ) -> DailyTargets {
        let bmr = BMR.mifflinStJeor(
            sex: sex,
            kg: currentWeightKg,
            cm: heightCm,
            age: ageYears
        )
        let tdee = TDEE.tdee(bmr: bmr, activity: activity)
        let clamped = DailyTarget.dailyTargetKcal(
            tdee: tdee,
            mode: .custom(percent: deficitPct * 100.0),
            sex: sex
        )
        let macros = MacroGrams.macroGrams(
            dailyKcal: clamped.kcal,
            split: split
        )
        return DailyTargets(kcal: clamped.kcal, macros: macros)
    }
}
