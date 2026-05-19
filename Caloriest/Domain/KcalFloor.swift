import Foundation

nonisolated enum KcalFloor {

    static func nhlbi(for sex: Sex) -> Int {
        switch sex {
        case .male:           return 1_500
        case .female:         return 1_200
        case .preferNotToSay: return 1_200
        }
    }

    static func effective(for sex: Sex, tdee: Double) -> Int {
        let flat = nhlbi(for: sex)
        let tdeeRelative = Int((tdee * 0.6).rounded())
        return max(flat, tdeeRelative)
    }
}
