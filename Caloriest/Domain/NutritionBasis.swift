import Foundation

nonisolated enum NutritionBasis: String {

    case eaten
    case per100
    case perPortion

    static let storageKey = "previewNutritionBasis"

    static func switchablePortion(_ grams: Double?) -> Double? {
        guard let grams, grams > 0, !PortionClamp.sameGrams(grams, 100) else { return nil }
        return grams
    }

    static func entryChoices(eatenGrams: Double, portionGrams: Double?) -> [NutritionBasis] {
        guard eatenGrams > 0 else { return [.per100] }
        var choices: [NutritionBasis] = [.eaten]
        if !PortionClamp.sameGrams(eatenGrams, 100) { choices.append(.per100) }
        if let portion = switchablePortion(portionGrams), !PortionClamp.sameGrams(eatenGrams, portion) { choices.append(.perPortion) }
        return choices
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
        Quantity.amount(grams, isLiquid: isLiquid)
    }
}
