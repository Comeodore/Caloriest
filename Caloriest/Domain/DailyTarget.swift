import Foundation

enum DailyTarget {

    static func dailyTarget(tdee: Double, mode: DeficitMode) -> Double {
        tdee * (1.0 + mode.signedFraction)
    }
}
