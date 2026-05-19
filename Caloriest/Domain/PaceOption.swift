import Foundation

nonisolated struct PaceOption: Hashable, Sendable {

    let value: Double

    let label: String

    let description: String
}

nonisolated enum PaceOptions {

    static let rawLose: [PaceOption] = [
        PaceOption(
            value: 0.25,
            label: "Gentle",
            description: "A comfortable pace with minimal restrictions. Preserves muscle well."
        ),
        PaceOption(
            value: 0.50,
            label: "Optimal",
            description: "The golden standard — steady progress without severe hunger."
        ),
        PaceOption(
            value: 0.75,
            label: "Intensive",
            description: "Noticeable restrictions. Best for higher starting weights."
        ),
        PaceOption(
            value: 1.00,
            label: "Aggressive",
            description: "A challenging pace. Not for long-term use or low body fat."
        )
    ]

    static let rawGain: [PaceOption] = [
        PaceOption(
            value: 0.15,
            label: "Lean Bulk",
            description: "Prioritises muscle growth while minimising fat gain."
        ),
        PaceOption(
            value: 0.25,
            label: "Steady",
            description: "Recommended pace for consistent muscle and weight gain."
        ),
        PaceOption(
            value: 0.30,
            label: "Faster — more fat gain",
            description: "Approaching the ceiling for natural lifters. Expect noticeable fat gain alongside muscle."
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
                let target = tdee - stop.value * 7700.0 / 7.0
                return target >= floor
            }
            return visible.isEmpty ? [rawLose[0]] : visible
        }
    }

    static func clamp(_ pace: Double, to goal: Goal, tdee: Double, sex: Sex) -> Double {
        let stops = options(for: goal, tdee: tdee, sex: sex)
        guard let firstStop = stops.first else { return pace }
        if let exact = stops.first(where: { abs($0.value - pace) < 0.001 }) {
            return exact.value
        }
        let lowerOrEq = stops.filter { $0.value <= pace }
        return (lowerOrEq.last ?? firstStop).value
    }
}
