import Foundation

nonisolated enum WeightLimits {

    static let minKg: Double = 30
    static let maxKg: Double = 220
    static let precision: Int = 1
    static let maxIntDigits: Int = 3

    static var rangeHint: String {
        "Enter \(Int(minKg))\u{2013}\(Int(maxKg)) kg"
    }

    static func clamp(_ kg: Double) -> Double {
        min(max(kg, minKg), maxKg)
    }

    static func isInRange(_ kg: Double) -> Bool {
        kg >= minKg && kg <= maxKg
    }
}
