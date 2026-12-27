import Foundation

nonisolated enum WheelStart {

    static let heightCm: Double = 170
    static let weightKg: Double = 70
    static let ageYears: Int = 30
    static let loseKg: Double = 5
    static let gainKg: Double = 3

    static func targetKg(goal: Goal, currentKg: Double) -> Double? {
        let wanted: Double
        switch goal {
        case .lose: wanted = currentKg - loseKg
        case .gain: wanted = currentKg + gainKg
        case .maintain: return nil
        }
        let tenths = (wanted * 10).rounded() / 10
        return TargetWeight.nearest(to: tenths, goal: goal, currentKg: currentKg)
    }
}
