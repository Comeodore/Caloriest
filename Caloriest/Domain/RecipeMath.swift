import Foundation

nonisolated struct RecipeIngredientPortion: Hashable {

    var grams: Double
    var per100g: CachedMacros
}

nonisolated enum RecipeMath {

    static let gramsRange: ClosedRange<Double> = 1...5000
    static let cookedWeightRange: ClosedRange<Double> = 1...20_000
    static let nameLengthRange: ClosedRange<Int> = 1...60
    static let ingredientCountRange: ClosedRange<Int> = 1...40

    static func totals(of portions: [RecipeIngredientPortion]) -> CachedMacros {
        portions.reduce(CachedMacros.zero) { sum, portion in
            sum + scaled(portion.per100g, by: portion.grams / 100.0)
        }
    }

    static func rawWeight(of portions: [RecipeIngredientPortion]) -> Double {
        portions.reduce(0) { $0 + $1.grams }
    }

    static func effectiveWeight(rawWeight: Double, cookedWeightG: Double?) -> Double {
        cookedWeightG ?? rawWeight
    }

    static func per100g(totals: CachedMacros, effectiveWeight: Double) -> CachedMacros {
        guard effectiveWeight > 0 else { return .zero }
        return scaled(totals, by: 100.0 / effectiveWeight)
    }

    static func isFixed(cookedWeightG: Double?) -> Bool {
        cookedWeightG == nil
    }

    static func cookedWarn(cooked: Double, raw: Double) -> Bool {
        cooked < raw * 0.25 || cooked > raw * 3.0
    }

    private static func scaled(_ macros: CachedMacros, by factor: Double) -> CachedMacros {
        CachedMacros(
            kcal: macros.kcal * factor,
            p: macros.p * factor,
            f: macros.f * factor,
            c: macros.c * factor
        )
    }
}
