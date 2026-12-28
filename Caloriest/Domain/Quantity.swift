import Foundation

nonisolated enum Quantity {

    static func number(_ value: Double) -> String {
        guard value.isFinite else { return MacroFormat.oneDecimal(value) }
        return value.formatted(.number.precision(.fractionLength(0...1)).rounded(rule: .toNearestOrAwayFromZero))
    }

    static func tenths(_ value: Double) -> String {
        guard value.isFinite else { return MacroFormat.oneDecimal(value) }
        return value.formatted(.number.precision(.fractionLength(1)).rounded(rule: .toNearestOrAwayFromZero))
    }

    static func amount(_ grams: Double, isLiquid: Bool?) -> String {
        let number = number(grams)
        return isLiquid == true ? String(localized: "\(number)\u{00A0}ml") : String(localized: "\(number)\u{00A0}g")
    }

    static func wholeGrams(_ grams: Double) -> String {
        amount(Double(MacroFormat.grams(grams)), isLiquid: false)
    }

    static func kilograms(_ kg: Double) -> String {
        let number = number(kg)
        return String(localized: "\(number)\u{00A0}kg")
    }

    static func centimeters(_ cm: Double) -> String {
        let number = number(cm)
        return String(localized: "\(number)\u{00A0}cm")
    }

    static func kcal(_ kcal: Double) -> String {
        let number = KcalFormat.plain(kcal)
        return String(localized: "\(number)\u{00A0}kcal")
    }

    static func kcal(_ kcal: Int) -> String {
        Self.kcal(Double(kcal))
    }

    static func kcalPer100(_ kcal: Double, isLiquid: Bool?) -> String {
        let number = KcalFormat.plain(kcal)
        return isLiquid == true
            ? String(localized: "\(number)\u{00A0}kcal / 100\u{00A0}ml")
            : String(localized: "\(number)\u{00A0}kcal / 100\u{00A0}g")
    }
}
