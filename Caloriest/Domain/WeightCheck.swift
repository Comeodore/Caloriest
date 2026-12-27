import Foundation

nonisolated enum WeightCheck: Equatable {

    case fine
    case outOfRange
    case unusual

    static let unusualChangeKg: Double = 5

    static func of(_ kg: Double, previous: Double?) -> WeightCheck {
        guard WeightLimits.isInRange(kg) else { return .outOfRange }
        guard let previous else { return .fine }
        let change = (abs(kg - previous) * 10).rounded() / 10
        return change > unusualChangeKg ? .unusual : .fine
    }
}
