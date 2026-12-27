import Foundation

nonisolated struct WeightChartScale: Equatable {

    static let minimumPaddingKg: Double = 1
    static let paddingFraction: Double = 0.10
    static let targetInclusionSpanFactor: Double = 2.5
    static let targetClearanceKg: Double = 1
    static let maxTickIntervals: Int = 4
    static let tickSteps: [Double] = [0.5, 1, 2, 5, 10, 20, 50, 100]

    static let fallback = WeightChartScale(
        lowerKg: WeightLimits.minKg,
        upperKg: WeightLimits.maxKg,
        showsTargetLine: false
    )

    let lowerKg: Double
    let upperKg: Double
    let showsTargetLine: Bool

    var domain: ClosedRange<Double> {
        lowerKg...upperKg
    }

    var tickStepKg: Double {
        let span = upperKg - lowerKg
        guard span > 0 else { return Self.tickSteps[0] }
        return Self.tickSteps.first { span / $0 <= Double(Self.maxTickIntervals) } ?? span
    }

    var tickPrecision: Int {
        tickStepKg < 1 ? 1 : 0
    }

    var ticksKg: [Double] {
        let step = tickStepKg
        guard step > 0 else { return [lowerKg, upperKg] }
        var values: [Double] = []
        var value = (lowerKg / step).rounded(.up) * step
        while value <= upperKg + step / 1000 {
            values.append(value)
            value += step
        }
        return values.count >= 2 ? values : [lowerKg, upperKg]
    }

    static func make(visibleKg: [Double], targetKg: Double?) -> WeightChartScale? {
        guard let lowest = visibleKg.min(), let highest = visibleKg.max() else { return nil }
        let padding = max(minimumPaddingKg, (highest - lowest) * paddingFraction)
        let lower = (lowest - padding).rounded(.down)
        let upper = (highest + padding).rounded(.up)
        let dataOnly = WeightChartScale(lowerKg: lower, upperKg: upper, showsTargetLine: false)
        guard let targetKg else { return dataOnly }
        let extendedLower = min(lower, (targetKg - targetClearanceKg).rounded(.down))
        let extendedUpper = max(upper, (targetKg + targetClearanceKg).rounded(.up))
        let admitsTarget = (extendedUpper - extendedLower) <= (upper - lower) * targetInclusionSpanFactor
        guard admitsTarget else { return dataOnly }
        return WeightChartScale(lowerKg: extendedLower, upperKg: extendedUpper, showsTargetLine: true)
    }
}
