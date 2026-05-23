import Foundation

@Observable
final nonisolated class OnboardingDraftViewModel {

    var username: String = ""
    var sex: Sex?
    var dateOfBirth: Date?
    var heightCm: Double?
    var currentKg: Double?
    var activity: ActivityLevel? = .moderate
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

    var dailyKcalRaw: Int? {
        guard let tdee, let goal else { return nil }
        return PaceKcal.dailyTargetRawKcal(
            tdee: tdee,
            goal: goal,
            pacePerWeekKg: pacePerWeekKg
        )
    }

    var dailyKcal: Int? {
        guard let tdee, let goal, let sex else { return nil }
        return PaceKcal.dailyTargetKcal(
            tdee: tdee,
            goal: goal,
            pacePerWeekKg: pacePerWeekKg,
            sex: sex
        )
    }

    var floorEngaged: Bool {
        guard let dailyKcalRaw, let sex, let tdee else { return false }
        return dailyKcalRaw < KcalFloor.effective(for: sex, tdee: tdee)
    }

    var deficitPct: Double {
        guard let tdee, let dailyKcal, tdee > 0, let goal else { return 0 }
        if goal == .maintain { return 0 }
        return (Double(dailyKcal) - tdee) / tdee
    }

    var macroSplit: MacroSplit {
        .default
    }
}
