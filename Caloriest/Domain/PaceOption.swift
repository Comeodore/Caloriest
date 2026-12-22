import Foundation

nonisolated struct PaceOption: Hashable {

    let fraction: Double
    let label: String
    let description: String
}

nonisolated enum PaceOptions {

    static let rawLose: [PaceOption] = [
        PaceOption(
            fraction: 0.10,
            label: String(localized: "Gentle"),
            description: String(localized: "A comfortable pace with minimal restrictions. Preserves muscle well.")
        ),
        PaceOption(
            fraction: 0.15,
            label: String(localized: "Optimal"),
            description: String(localized: "The golden standard — steady progress without severe hunger.")
        ),
        PaceOption(
            fraction: 0.20,
            label: String(localized: "Intensive"),
            description: String(localized: "Noticeable restrictions. Best for higher starting weights.")
        )
    ]

    static let rawGain: [PaceOption] = [
        PaceOption(
            fraction: 0.05,
            label: String(localized: "Lean Bulk"),
            description: String(localized: "Prioritises muscle growth while minimising fat gain. Best for advanced lifters.")
        ),
        PaceOption(
            fraction: 0.10,
            label: String(localized: "Steady"),
            description: String(localized: "Recommended pace for consistent muscle and weight gain.")
        ),
        PaceOption(
            fraction: 0.15,
            label: String(localized: "Faster — more fat gain"),
            description: String(localized: "Approaching the ceiling for natural lifters. Expect noticeable fat gain alongside muscle.")
        )
    ]

    static func options(for goal: Goal, tdee: Double, sex: Sex) -> [PaceOption] {
        switch goal {
        case .maintain:
            return []
        case .gain:
            return rawGain
        case .lose:
            let floor = Double(KcalFloor.effective(for: sex, tdee: tdee))
            let visible = rawLose.filter { stop in
                let target = tdee * (1.0 - stop.fraction)
                return target >= floor
            }
            return visible.isEmpty ? [rawLose[0]] : visible
        }
    }

    static func clamp(_ fraction: Double, to goal: Goal, tdee: Double, sex: Sex) -> Double {
        let stops = options(for: goal, tdee: tdee, sex: sex)
        guard let firstStop = stops.first else { return fraction }
        if let exact = stops.first(where: { abs($0.fraction - fraction) < 0.0001 }) {
            return exact.fraction
        }
        let lowerOrEq = stops.filter { $0.fraction <= fraction }
        return (lowerOrEq.last ?? firstStop).fraction
    }
}
