import Foundation

nonisolated enum NutritionBasis: String {

    case per100
    case perPortion

    static let storageKey = "previewNutritionBasis"

    static func switchablePortion(_ grams: Double?) -> Double? {
        guard let grams, grams > 0, !PortionClamp.sameGrams(grams, 100) else { return nil }
        return grams
    }

    static func perPortionMacros(per100: CachedMacros?, portionGrams: Double?) -> CachedMacros? {
        guard let per100, let portionGrams, portionGrams > 0 else { return nil }
        return per100.scaled(by: portionGrams / 100.0)
    }

    static func perPortionKcal(per100Kcal: Double?, portionGrams: Double?) -> Double? {
        guard let per100Kcal, let portionGrams, portionGrams > 0 else { return nil }
        return per100Kcal * portionGrams / 100.0
    }

    static func amountLabel(grams: Double, isLiquid: Bool) -> String {
        "\(MacroFormat.oneDecimal(grams)) \(MacroFormat.unitShort(isLiquid: isLiquid))"
    }
}
