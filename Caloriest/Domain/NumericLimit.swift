import Foundation

nonisolated struct NumericLimit: Equatable {

    let range: ClosedRange<Double>
    let precision: Int
    let message: String

    var intDigits: Int {
        String(Int(range.upperBound)).count
    }

    var widestText: String {
        let whole = String(repeating: "8", count: intDigits)
        return precision == 0 ? whole : whole + "." + String(repeating: "8", count: precision)
    }
}

nonisolated extension NumericLimit {

    static var weight: NumericLimit {
        bounded(WeightLimits.range, unit: String(localized: "kg"))
    }

    static var height: NumericLimit {
        bounded(HeightLimits.range, unit: String(localized: "cm"))
    }

    static var dailyKcal: NumericLimit {
        NumericLimit(
            range: 0...Double(NutritionLimits.dailyTargetKcal),
            precision: 0,
            message: String(localized: "The largest is \(KcalFormat.plain(NutritionLimits.dailyTargetKcal)) kcal")
        )
    }

    static var productKcal: NumericLimit {
        NumericLimit(range: dailyKcal.range, precision: 1, message: dailyKcal.message)
    }

    static var macroGrams: NumericLimit {
        NumericLimit(
            range: 0...NutritionLimits.customMacroGrams,
            precision: 1,
            message: String(localized: "The largest is \(Int(NutritionLimits.customMacroGrams)) g")
        )
    }

    static func amount(isLiquid: Bool?) -> NumericLimit {
        let largest = Quantity.amount(NutritionLimits.typedPortionGrams, isLiquid: isLiquid)
        return NumericLimit(
            range: PortionClamp.portion.minGrams...NutritionLimits.typedPortionGrams,
            precision: 1,
            message: String(localized: "The largest amount is \(largest)")
        )
    }

    static func ingredient(isLiquid: Bool?) -> NumericLimit {
        let largest = Quantity.amount(RecipeMath.gramsRange.upperBound, isLiquid: isLiquid)
        return NumericLimit(
            range: RecipeMath.gramsRange,
            precision: 1,
            message: String(localized: "Enter 1 to \(largest)")
        )
    }

    static func cookedWeight(isLiquid: Bool?) -> NumericLimit {
        let largest = Quantity.amount(RecipeMath.cookedWeightRange.upperBound, isLiquid: isLiquid)
        return NumericLimit(
            range: RecipeMath.cookedWeightRange,
            precision: 1,
            message: String(localized: "The largest weight is \(largest)")
        )
    }

    static var reminderCount: NumericLimit {
        let range = WeighInReminder.customCountRange
        return NumericLimit(
            range: Double(range.lowerBound)...Double(range.upperBound),
            precision: 0,
            message: String(localized: "Enter \(range.lowerBound)\u{2013}\(range.upperBound)")
        )
    }

    private static func bounded(_ range: ClosedRange<Double>, unit: String) -> NumericLimit {
        NumericLimit(
            range: range,
            precision: 1,
            message: String(localized: "Enter \(Int(range.lowerBound))\u{2013}\(Int(range.upperBound)) \(unit)")
        )
    }
}
