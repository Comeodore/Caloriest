import Foundation

nonisolated enum HeightLimits {

    static let minCm: Double = 120
    static let maxCm: Double = 220
    static let range: ClosedRange<Double> = minCm...maxCm
}
