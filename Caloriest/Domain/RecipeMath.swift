import Foundation

nonisolated struct RecipeIngredientPortion: Hashable {

    var grams: Double
    var per100g: CachedMacros
}

nonisolated enum RecipeMath {

    static let gramsRange: ClosedRange<Double> = 1...5000
    static let cookedWeightRange: ClosedRange<Double> = 1...20_000
    static let nameLengthRange: ClosedRange<Int> = 1...60
    static let descriptionLengthRange: ClosedRange<Int> = 0...2000
    static let ingredientCountRange: ClosedRange<Int> = 1...40

    static func kcal(grams: Double, per100g: CachedMacros) -> Double {
        grams / 100.0 * per100g.kcal
    }

    static func totals(of portions: [RecipeIngredientPortion]) -> CachedMacros {
        let sum = portions.reduce(CachedMacros.zero) { sum, portion in
            sum + portion.per100g.scaled(by: portion.grams / 100.0)
        }
        guard portions.contains(where: \.per100g.areMacrosUnknown) else { return sum }
        return CachedMacros(kcal: sum.kcal, p: 0, f: 0, c: 0)
    }

    static func rawWeight(of portions: [RecipeIngredientPortion]) -> Double {
        portions.reduce(0) { $0 + $1.grams }
    }

    static func effectiveWeight(rawWeight: Double, cookedWeightG: Double?) -> Double {
        cookedWeightG ?? rawWeight
    }

    static func per100g(totals: CachedMacros, effectiveWeight: Double) -> CachedMacros {
        guard effectiveWeight > 0 else { return .zero }
        return totals.scaled(by: 100.0 / effectiveWeight)
    }

    static func isFixed(cookedWeightG: Double?) -> Bool {
        cookedWeightG == nil
    }

    static func cookedWarn(cooked: Double, raw: Double) -> Bool {
        cooked < raw * 0.25 || cooked > raw * 3.0
    }
}
