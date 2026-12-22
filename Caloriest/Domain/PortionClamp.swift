import Foundation

nonisolated struct PortionClamp {

    static let portion = PortionClamp(minGrams: 1, cap: NutritionLimits.portionGrams)

    let minGrams: Double
    let cap: Double

    func clamp(_ value: Double) -> Double {
        min(max(minGrams, value), cap)
    }

    func scaled(_ grams: Double, by factor: Double) -> Double {
        clamp((grams * factor * 10).rounded() / 10)
    }

    func willSoftCap(_ value: Double) -> Bool {
        value > cap
    }

    static func sameGrams(_ lhs: Double?, _ rhs: Double?) -> Bool {
        guard let lhs, let rhs else { return lhs == nil && rhs == nil }
        return MacroFormat.oneDecimal(lhs) == MacroFormat.oneDecimal(rhs)
    }
}
