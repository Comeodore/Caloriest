import Foundation

nonisolated enum WeightLimits {

    static let minKg: Double = 30
    static let maxKg: Double = 220
    static let precision: Int = 1
    static let maxIntDigits: Int = 4
    static let range: ClosedRange<Double> = minKg...maxKg

    static var rangeHint: String {
        String(localized: "Enter \(Int(minKg))\u{2013}\(Int(maxKg)) kg")
    }

    static func isInRange(_ kg: Double) -> Bool {
        range.contains(kg)
    }
}
