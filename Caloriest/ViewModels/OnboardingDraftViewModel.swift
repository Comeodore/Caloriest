import CaloriestShared
import Foundation

@Observable
final nonisolated class OnboardingDraftViewModel {

    var username: String = ""
    var sex: Sex? {
        didSet { reclampPace() }
    }

    var dateOfBirth: Date? {
        didSet { reclampPace() }
    }

    var heightCm: Double? {
        didSet { reclampPace() }
    }

    var currentKg: Double? {
        didSet { reclampPace() }
    }

    var activity: ActivityLevel? {
        didSet { reclampPace() }
    }

    var goal: Goal? {
        didSet { reclampPace() }
    }

    var paceFraction: Double = 0.10
    var targetKg: Double?
    var usernameClaimError: Bool = false

    private func reclampPace() {
        guard let goal, goal != .maintain, let sex, let tdee else { return }
        paceFraction = PaceOptions.clamp(paceFraction, to: goal, tdee: tdee, sex: sex)
    }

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
        guard let dailyKcalRaw, let dailyKcal else { return false }
        return dailyKcal != dailyKcalRaw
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
