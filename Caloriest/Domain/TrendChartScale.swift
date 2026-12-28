import Foundation

nonisolated struct TrendChartScale: Equatable {

    static let minimumPadding: Double = 1
    static let paddingFraction: Double = 0.10
    static let targetInclusionSpanFactor: Double = 2.5
    static let targetClearance: Double = 1
    static let maxTickIntervals: Int = 4
    static let tickSteps: [Double] = [0.5, 1, 2, 5, 10, 20, 50, 100]

    static let fallback = TrendChartScale(lower: 0, upper: 100, showsTargetLine: false)

    let lower: Double
    let upper: Double
    let showsTargetLine: Bool

    var domain: ClosedRange<Double> {
        lower...upper
    }

    var tickStep: Double {
        let span = upper - lower
        guard span > 0 else { return Self.tickSteps[0] }
        return Self.tickSteps.first { span / $0 <= Double(Self.maxTickIntervals) } ?? span
    }

    var tickPrecision: Int {
        tickStep < 1 ? 1 : 0
    }

    var ticks: [Double] {
        let step = tickStep
        guard step > 0 else { return [lower, upper] }
        var values: [Double] = []
        var value = (lower / step).rounded(.up) * step
        while value <= upper + step / 1000 {
            values.append(value)
            value += step
        }
        return values.count >= 2 ? values : [lower, upper]
    }

    static func make(visible: [Double], target: Double?) -> TrendChartScale? {
        guard let lowest = visible.min(), let highest = visible.max() else { return nil }
        let padding = max(minimumPadding, (highest - lowest) * paddingFraction)
        let lower = (lowest - padding).rounded(.down)
        let upper = (highest + padding).rounded(.up)
        let dataOnly = TrendChartScale(lower: lower, upper: upper, showsTargetLine: false)
        guard let target else { return dataOnly }
        let extendedLower = min(lower, (target - targetClearance).rounded(.down))
        let extendedUpper = max(upper, (target + targetClearance).rounded(.up))
        let admitsTarget = (extendedUpper - extendedLower) <= (upper - lower) * targetInclusionSpanFactor
        guard admitsTarget else { return dataOnly }
        return TrendChartScale(lower: extendedLower, upper: extendedUpper, showsTargetLine: true)
    }
}
