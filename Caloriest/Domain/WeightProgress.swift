import Foundation

nonisolated struct WeightProgress: Equatable {

    nonisolated enum Target: Equatable {
        case unset
        case toGo(kg: Double)
        case reached
    }

    static let reachedToleranceKg: Double = 0.05

    let deltaKg: Double?
    let target: Target

    static func make(
        visible sortedVisible: [WeightSample],
        currentKg: Double?,
        goal: Goal?,
        targetKg: Double?
    ) -> WeightProgress {
        WeightProgress(
            deltaKg: delta(in: sortedVisible),
            target: targetState(currentKg: currentKg, goal: goal, targetKg: targetKg)
        )
    }

    private static func delta(in sortedVisible: [WeightSample]) -> Double? {
        guard sortedVisible.count >= 2, let first = sortedVisible.first, let last = sortedVisible.last else {
            return nil
        }
        return last.kg - first.kg
    }

    private static func targetState(currentKg: Double?, goal: Goal?, targetKg: Double?) -> Target {
        guard let goal, goal != .maintain, let targetKg, let currentKg else { return .unset }
        let remaining = goal == .lose ? currentKg - targetKg : targetKg - currentKg
        return remaining < reachedToleranceKg ? .reached : .toGo(kg: remaining)
    }
}
