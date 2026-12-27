import Foundation

nonisolated enum MacroMath {

    static func kcal(protein: Double, fat: Double, carbs: Double) -> Double {
        4.0 * protein + 9.0 * fat + 4.0 * carbs
    }

    static func split(fromGramsProtein protein: Double, fat: Double, carbs: Double) -> MacroSplit? {
        let proteinKcal = 4.0 * protein
        let fatKcal = 9.0 * fat
        let carbsKcal = 4.0 * carbs
        let total = proteinKcal + fatKcal + carbsKcal
        guard total > 0 else { return nil }
        return MacroSplit(
            protein: proteinKcal / total,
            fat: fatKcal / total,
            carbs: carbsKcal / total
        )
    }
}
