import CaloriestShared
import Foundation

nonisolated enum TDEE {

    static func tdee(bmr: Double, activity: ActivityLevel) -> Double {
        bmr * activity.multiplier
    }
}
