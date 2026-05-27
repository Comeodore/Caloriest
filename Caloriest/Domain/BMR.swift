import CaloriestShared
import Foundation

nonisolated enum BMR {

    static func mifflinStJeor(sex: Sex, kg: Double, cm: Double, age: Int) -> Double {
        let base = 10.0 * kg + 6.25 * cm - 5.0 * Double(age)
        switch sex {
        case .male:
            return base + 5
        case .female:
            return base - 161
        case .preferNotToSay:
            return base + (5.0 - 161.0) / 2.0
        }
    }
}
