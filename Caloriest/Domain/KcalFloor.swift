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

struct DailyTargetKcal: Equatable, Sendable {

    let kcal: Double

    let clampedToFloor: Bool
}

extension DailyTarget {

    static func dailyTargetKcal(tdee: Double, mode: DeficitMode, sex: Sex) -> DailyTargetKcal {
        let raw = dailyTarget(tdee: tdee, mode: mode)
        let floor = Double(KcalFloor.effective(for: sex, tdee: tdee))
        if raw < floor {
            return DailyTargetKcal(kcal: floor, clampedToFloor: true)
        }
        return DailyTargetKcal(kcal: raw, clampedToFloor: false)
    }
}
