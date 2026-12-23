import Foundation

@Observable
final nonisolated class OnboardingDraftViewModel {

    enum TargetProblem: Equatable {
        case mustBeBelow(kg: Double)
        case mustBeAbove(kg: Double)

        var message: String {
            switch self {
            case let .mustBeBelow(kg): String(localized: "Enter less than \(kg.formatted()) kg")
            case let .mustBeAbove(kg): String(localized: "Enter more than \(kg.formatted()) kg")
            }
        }
    }

    var sex: Sex?
    var dateOfBirth: Date?
    var heightCm: Double?
    var currentKg: Double?
    var activity: ActivityLevel?
    var goal: Goal?
    var targetKg: Double?
    private var chosenPace: Double = 0.10

    var paceFraction: Double {
        get {
            guard let goal, goal != .maintain, let sex, let tdee else { return chosenPace }
            return PaceOptions.clamp(chosenPace, to: goal, tdee: tdee, sex: sex)
        }
        set {
            chosenPace = newValue
        }
    }

    var paceStops: [PaceOption] {
        guard let goal, let tdee, let sex else { return [] }
        return PaceOptions.options(for: goal, tdee: tdee, sex: sex)
    }

    var activePace: PaceOption? {
        paceStops.first { abs($0.fraction - paceFraction) < 0.0001 } ?? paceStops.first
    }

    var targetDeltaKg: Double? {
        guard let currentKg, let targetKg else { return nil }
        return targetKg - currentKg
    }

    var targetProblem: TargetProblem? {
        guard let currentKg, let targetDeltaKg else { return nil }
        switch goal {
        case .lose where targetDeltaKg >= 0: return .mustBeBelow(kg: currentKg)
        case .gain where targetDeltaKg <= 0: return .mustBeAbove(kg: currentKg)
        default: return nil
        }
    }

    var healthyRangeKg: ClosedRange<Double>? {
        heightCm.map(HealthyWeight.rangeKg)
    }

    var targetIsBelowHealthy: Bool {
        guard goal != .maintain, let targetKg, let heightCm else { return false }
        return HealthyWeight.isBelow(kg: targetKg, heightCm: heightCm)
    }

    var ageYears: Int? {
        guard let dob = dateOfBirth else { return nil }
        return Age.years(bornOn: dob, on: .today())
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

    var floorKcal: Int? {
        guard let sex, let tdee else { return nil }
        return KcalFloor.effective(for: sex, tdee: tdee)
    }

    var maintenanceDeltaKcal: Int? {
        guard let dailyKcal, let tdee else { return nil }
        return dailyKcal - Int(tdee.rounded())
    }

    var forecast: PlanForecast? {
        PlanForecast(
            dailyKcal: dailyKcal,
            tdee: tdee,
            currentKg: currentKg,
            targetKg: goal == .maintain ? nil : targetKg
        )
    }

    var cannotLoseSafely: Bool {
        guard goal == .lose, let forecast else { return false }
        return !forecast.leads(towards: .lose)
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

extension OnboardingDraftViewModel {

    struct Answers: Codable, Equatable {
        var sex: Sex?
        var dateOfBirth: Date?
        var heightCm: Double?
        var currentKg: Double?
        var activity: ActivityLevel?
        var goal: Goal?
        var targetKg: Double?
        var pace: Double?
    }

    var answers: Answers {
        get {
            Answers(
                sex: sex,
                dateOfBirth: dateOfBirth,
                heightCm: heightCm,
                currentKg: currentKg,
                activity: activity,
                goal: goal,
                targetKg: targetKg,
                pace: chosenPace
            )
        }
        set {
            sex = newValue.sex
            dateOfBirth = newValue.dateOfBirth
            heightCm = newValue.heightCm
            currentKg = newValue.currentKg
            activity = newValue.activity
            goal = newValue.goal
            targetKg = newValue.targetKg
            chosenPace = newValue.pace ?? chosenPace
        }
    }
}
