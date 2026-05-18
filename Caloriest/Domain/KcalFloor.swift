import Foundation

enum KcalFloor {

    static let female: Double = 1_200

    static let male: Double = 1_500

    static let preferNotToSay: Double = 1_200

    static func forSex(_ sex: Sex) -> Double {
        switch sex {
        case .male:           return male
        case .female:         return female
        case .preferNotToSay: return preferNotToSay
        }
    }
}

struct DailyTargetKcal: Equatable, Sendable {

    let kcal: Double

    let clampedToFloor: Bool
}

extension DailyTarget {

    static func dailyTargetKcal(tdee: Double, mode: DeficitMode, sex: Sex) -> DailyTargetKcal {
        let raw = dailyTarget(tdee: tdee, mode: mode)
        let floor = KcalFloor.forSex(sex)
        if raw < floor {
            return DailyTargetKcal(kcal: floor, clampedToFloor: true)
        }
        return DailyTargetKcal(kcal: raw, clampedToFloor: false)
    }
}
