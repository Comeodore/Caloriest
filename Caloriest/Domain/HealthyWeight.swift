import Foundation

nonisolated enum HealthyWeight {

    static let bodyMassIndex: ClosedRange<Double> = 18.5...24.9

    static func rangeKg(heightCm: Double) -> ClosedRange<Double> {
        let squareMetres = pow(heightCm / 100, 2)
        let lower = (bodyMassIndex.lowerBound * squareMetres * 10).rounded(.up) / 10
        let upper = (bodyMassIndex.upperBound * squareMetres * 10).rounded(.down) / 10
        return lower...max(lower, upper)
    }

    static func isBelow(kg: Double, heightCm: Double) -> Bool {
        kg < rangeKg(heightCm: heightCm).lowerBound
    }
}
