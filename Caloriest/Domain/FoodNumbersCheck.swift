import Foundation

nonisolated enum FoodNumbersCheck {

    enum Doubt: Equatable {
        case moreThanPureFat
        case macrosOverHundred(grams: Double)
        case caloriesDisagree(expectedKcal: Int)
    }

    static let pureFatKcal: Double = 900

    private static let kcalPerGramOfFibre: Double = 2
    private static let kcalPerGramOfAlcohol: Double = 7
    private static let mostAlcoholGrams: Double = 40
    private static let labelTolerance: Double = 0.2
    private static let roundingKcal: Double = 10

    static func doubt(per100g macros: CachedMacros, isLiquid: Bool) -> Doubt? {
        let grams = ((macros.p + macros.f + macros.c) * 10).rounded() / 10
        if grams > 100 { return .macrosOverHundred(grams: grams) }
        if macros.kcal > pureFatKcal { return .moreThanPureFat }
        guard grams > 0 else { return nil }

        let expected = MacroMath.kcal(protein: macros.p, fat: macros.f, carbs: macros.c)
        let undeclared = 100 - grams
        let allCarbsAsFibre = expected - macros.c * (4 - kcalPerGramOfFibre)
        let least = allCarbsAsFibre * (1 - labelTolerance) - roundingKcal
        let extra = isLiquid
            ? min(undeclared, mostAlcoholGrams) * kcalPerGramOfAlcohol
            : undeclared * kcalPerGramOfFibre
        let most = expected * (1 + labelTolerance) + extra + roundingKcal

        let macrosEntered = [macros.p, macros.f, macros.c].count { $0 > 0 }
        let isTooHigh = macros.kcal > most && macrosEntered > 1
        return macros.kcal < least || isTooHigh ? .caloriesDisagree(expectedKcal: Int(expected.rounded())) : nil
    }
}
