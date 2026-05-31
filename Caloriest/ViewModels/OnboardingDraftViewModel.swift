import CaloriestShared
import Foundation

@Observable
final nonisolated class OnboardingDraftViewModel {

    var username: String = ""
    var sex: Sex?
    var dateOfBirth: Date?
    var heightCm: Double?
    var currentKg: Double?
    var activity: ActivityLevel?
    var goal: Goal?
    var paceFraction: Double = 0.10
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
            paceFraction: paceFraction
        )
    }

    var dailyKcal: Int? {
        guard let tdee, let goal, let sex else { return nil }
        return PaceKcal.dailyTargetKcal(
            tdee: tdee,
            goal: goal,
            paceFraction: paceFraction,
            sex: sex
        )
    }

    var pacePerWeekKgDerived: Double? {
        guard let tdee, let goal, goal != .maintain else { return nil }
        return PaceKcal.pacePerWeekKg(fraction: paceFraction, tdee: tdee)
    }

    var floorEngaged: Bool {
        guard let dailyKcalRaw, let sex, let tdee else { return false }
        return dailyKcalRaw < KcalFloor.effective(for: sex, tdee: tdee)
    }

    var deficitPct: Double? {
        guard let goal, goal != .maintain else { return nil }
        return goal == .lose ? -paceFraction : paceFraction
    }

    var macroSplit: MacroSplit {
        .default
    }
}

extension RevealMetrics {

    init(draft: OnboardingDraftViewModel) {
        self.init(
            goal: draft.goal,
            tdee: draft.tdee,
            sex: draft.sex,
            activity: draft.activity,
            paceFraction: draft.paceFraction,
            dailyKcal: draft.dailyKcal,
            pacePerWeekKgDerived: draft.pacePerWeekKgDerived,
            currentKg: draft.currentKg,
            targetKg: draft.targetKg,
            macroSplit: draft.macroSplit
        )
    }
}
