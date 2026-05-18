import Foundation

struct MacroGrams: Equatable, Sendable {
    let protein: Double
    let fat: Double
    let carbs: Double

    static func macroGrams(dailyKcal: Double, split: MacroSplit) -> MacroGrams {
        MacroGrams(
            protein: (dailyKcal * split.protein) / 4.0,
            fat: (dailyKcal * split.fat) / 9.0,
            carbs: (dailyKcal * split.carbs) / 4.0
        )
    }
}
