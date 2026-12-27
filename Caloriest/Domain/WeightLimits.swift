import Foundation

nonisolated enum WeightLimits {

    static let minKg: Double = 30
    static let maxKg: Double = 220
    static let range: ClosedRange<Double> = minKg...maxKg

    static func isInRange(_ kg: Double) -> Bool {
        range.contains(kg)
    }
}
