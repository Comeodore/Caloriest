import CaloriestShared
import Foundation

nonisolated enum KcalFloor {

    static func nhlbi(for sex: Sex) -> Int {
        switch sex {
        case .male: 1500
        case .female: 1200
        case .preferNotToSay: 1200
        }
    }

    static func effective(for sex: Sex, tdee: Double) -> Int {
        let flat = nhlbi(for: sex)
        let tdeeRelative = Int((tdee * 0.6).rounded())
        return max(flat, tdeeRelative)
    }
}
