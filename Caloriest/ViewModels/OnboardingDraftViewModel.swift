import Foundation

@Observable
nonisolated final class OnboardingDraftViewModel {

    var username: String = ""

    var sex: Sex?

    var dateOfBirth: Date?

    var heightCm: Double?

    var currentKg: Double?

    var activity: ActivityLevel?

    var goal: Goal?

    var pacePerWeekKg: Double = 0.5

    var targetKg: Double?

    var usernameClaimError: Bool = false

    var ageYears: Int? {
        guard let dob = dateOfBirth else { return nil }
        return AppCalendar.shared.dateComponents([.year], from: dob, to: Date()).year
    }

    var bmr: Double? {
        guard let sex, let currentKg, let heightCm, let ageYears else { return nil }
        return BMR.mifflinStJeor(sex: sex, kg: currentKg, cm: heightCm, age: ageYears)
    }

    var tdee: Double? {
        guard let bmr, let activity else { return nil }
        return TDEE.tdee(bmr: bmr, activity: activity)
    }

    var deficitPct: Double {
        guard let goal else { return 0 }
        let magnitude = max(0.05, min(0.20, pacePerWeekKg / 5.0))
        switch goal {
        case .lose:     return -magnitude
        case .gain:     return  magnitude
        case .maintain: return 0
        }
    }

    var dailyKcalRaw: Double? {
        guard let tdee else { return nil }
        return tdee * (1.0 + deficitPct)
    }

    var dailyKcal: Double? {
        guard let dailyKcalRaw, let sex else { return nil }
        return max(dailyKcalRaw, KcalFloor.forSex(sex))
    }

    var floorEngaged: Bool {
        guard let dailyKcalRaw, let sex else { return false }
        return dailyKcalRaw < KcalFloor.forSex(sex)
    }

    var macroSplit: MacroSplit { .default }
}
