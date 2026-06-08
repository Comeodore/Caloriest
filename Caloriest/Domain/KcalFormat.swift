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

    static func unitShort(isLiquid: Bool) -> String {
        isLiquid ? "ml" : "g"
    }

    static func unitLong(isLiquid: Bool) -> String {
        isLiquid ? "milliliters" : "grams"
    }
}
