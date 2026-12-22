import Foundation

nonisolated extension Double {

    private static let largestWholeNumber = 999_999_999.0

    var wholeNumber: Int {
        guard !isNaN else { return 0 }
        return Int(Swift.min(Swift.max(self, -Self.largestWholeNumber), Self.largestWholeNumber).rounded())
    }
}

nonisolated enum KcalFormat {

    static func rounded(_ kcal: Double) -> Int {
        kcal.wholeNumber
    }

    static func plain(_ kcal: Int) -> String {
        kcal.formatted()
    }

    static func plain(_ kcal: Double) -> String {
        plain(rounded(kcal))
    }
}

nonisolated enum MacroFormat {

    static func grams(_ value: Double) -> Int {
        value.wholeNumber
    }

    static func grams(_ value: Double?) -> Int {
        grams(value ?? 0)
    }

    static func oneDecimal(_ value: Double) -> String {
        decimal(value, precision: 1)
    }

    static func decimal(_ value: Double, precision: Int, trimTrailingZeros: Bool = true) -> String {
        guard value.isFinite else { return "—" }
        let factor = pow(10.0, Double(precision))
        let rounded = (value * factor).rounded() / factor
        if precision == 0 {
            return String(rounded.wholeNumber)
        }
        if trimTrailingZeros, rounded == rounded.rounded() {
            return String(rounded.wholeNumber)
        }
        return String(format: "%.\(precision)f", rounded)
    }

    static func unitShort(isLiquid: Bool) -> String {
        isLiquid ? String(localized: "ml") : String(localized: "g")
    }

    static func unitLong(isLiquid: Bool) -> String {
        isLiquid ? String(localized: "milliliters") : String(localized: "grams")
    }
}
