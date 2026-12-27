import Foundation

nonisolated enum TargetWeight {

    static func range(goal: Goal, currentKg: Double) -> ClosedRange<Double>? {
        let current = WeightTenths.of(currentKg)
        var lowest = WeightTenths.of(WeightLimits.minKg)
        var highest = WeightTenths.of(WeightLimits.maxKg)
        switch goal {
        case .lose: highest = min(highest, current - 1)
        case .gain: lowest = max(lowest, current + 1)
        case .maintain: return nil
        }
        guard lowest <= highest else { return nil }
        return Double(lowest) / 10...Double(highest) / 10
    }

    static func nearest(to kg: Double, goal: Goal, currentKg: Double) -> Double? {
        let rounded = Double(WeightTenths.of(kg)) / 10
        return range(goal: goal, currentKg: currentKg).map { min(max(rounded, $0.lowerBound), $0.upperBound) }
    }
}
