import Foundation

nonisolated enum ProductFacts {

    static func pack(_ grams: Double?, isLiquid: Bool) -> String? {
        guard let grams, grams > 0 else { return nil }
        return String(localized: "\(Quantity.amount(grams, isLiquid: isLiquid)) pack")
    }

    static func per100(_ kcal: Double, isLiquid: Bool) -> String {
        "\(Quantity.amount(100, isLiquid: isLiquid)) · \(Quantity.kcal(kcal))"
    }

    static func serving(_ grams: Double?, kcalPer100: Double, isLiquid: Bool) -> String? {
        guard let grams, grams > 0 else { return nil }
        let amount = Quantity.amount(grams, isLiquid: isLiquid)
        return String(localized: "Serving \(amount) · \(Quantity.kcal(kcalPer100 * grams / 100))")
    }

    static func joined(_ parts: String?...) -> String? {
        let known = parts.compactMap { $0?.trimmedNonEmpty }
        return known.isEmpty ? nil : known.joined(separator: " · ")
    }
}
