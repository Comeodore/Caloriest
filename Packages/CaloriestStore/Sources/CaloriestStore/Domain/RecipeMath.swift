import Foundation

nonisolated enum RecipeMath {

    static func totals(of portions: [(grams: Double, per100: Nutrition)]) -> Nutrition {
        portions.reduce(.zero) { $0 + $1.per100.scaled(by: $1.grams / 100) }
    }

    static func rawWeight(of portions: [(grams: Double, per100: Nutrition)]) -> Double {
        portions.reduce(0) { $0 + $1.grams }
    }

    static func per100(totals: Nutrition, effectiveWeight: Double) -> Nutrition {
        guard effectiveWeight > 0 else { return .zero }
        return totals.scaled(by: 100 / effectiveWeight)
    }
}
