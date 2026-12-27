import Foundation

nonisolated struct DayTarget: Equatable {

    static let macroToleranceG: Double = 0.05

    let kcal: Int
    let protein: Double
    let fat: Double
    let carbs: Double

    init(kcal: Int, macros: MacroGrams) {
        self.kcal = kcal
        self.protein = macros.protein
        self.fat = macros.fat
        self.carbs = macros.carbs
    }

    static func calculated(kcal: Int) -> DayTarget {
        DayTarget(kcal: kcal, macros: .from(dailyKcal: Double(kcal), split: .default))
    }

    var macros: MacroGrams {
        MacroGrams(protein: protein, fat: fat, carbs: carbs)
    }

    func isSame(as other: DayTarget) -> Bool {
        kcal == other.kcal
            && abs(protein - other.protein) < Self.macroToleranceG
            && abs(fat - other.fat) < Self.macroToleranceG
            && abs(carbs - other.carbs) < Self.macroToleranceG
    }
}
