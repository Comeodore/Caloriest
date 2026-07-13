import Foundation

nonisolated enum KcalFormat {

    static func rounded(_ kcal: Double) -> Int {
        Int(kcal.rounded())
    }

    static func plain(_ kcal: Int) -> String {
        String(kcal)
    }

    static func plain(_ kcal: Double) -> String {
        plain(rounded(kcal))
    }
}

nonisolated enum MacroFormat {

    static func grams(_ value: Double) -> Int {
        Int(value.rounded())
    }

    static func grams(_ value: Double?) -> Int {
        grams(value ?? 0)
    }

    static func oneDecimal(_ value: Double) -> String {
        decimal(value, precision: 1)
    }

    static func decimal(_ value: Double, precision: Int, trimTrailingZeros: Bool = true) -> String {
        let factor = pow(10.0, Double(precision))
        let rounded = (value * factor).rounded() / factor
        if precision == 0 {
            return String(Int(rounded.rounded()))
        }
        if trimTrailingZeros, rounded == rounded.rounded() {
            return String(Int(rounded))
        }
        return String(format: "%.\(precision)f", rounded)
    }

    static func unitShort(isLiquid: Bool) -> String {
        isLiquid ? "ml" : "g"
    }

    static func unitLong(isLiquid: Bool) -> String {
        isLiquid ? "milliliters" : "grams"
    }
}
