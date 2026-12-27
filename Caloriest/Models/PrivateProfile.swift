import Foundation

nonisolated struct PrivateProfile: Equatable {
    var displayName: String?
    var sex: Sex
    var dateOfBirth: CalendarDay
    var heightCm: Double
    var activity: ActivityLevel
    var goal: Goal
    var targetKg: Double?
    var deficitPct: Double?
    var macroSplit: MacroSplit
    var manualDailyKcal: Int?
    var manualMacrosG: MacroTargetsG?
    var targetHistory: TargetHistory?
}

nonisolated extension PrivateProfile {
    init(from draft: OnboardingDraftViewModel, displayName: String?) {
        let goal = draft.goal ?? .maintain
        let deficitPct: Double? = switch goal {
        case .maintain:
            nil
        case .lose, .gain:
            if let tdee = draft.tdee, tdee > 0 {
                goal == .lose ? -draft.paceFraction : draft.paceFraction
            } else {
                nil
            }
        }
        self.init(
            displayName: displayName?.trimmedNonEmpty,
            sex: draft.sex ?? .preferNotToSay,
            dateOfBirth: CalendarDay(date: draft.dateOfBirth ?? AppClock.now(), timeZone: .current),
            heightCm: draft.heightCm ?? 0,
            activity: draft.activity ?? .moderate,
            goal: goal,
            targetKg: goal == .maintain ? nil : draft.targetKg,
            deficitPct: deficitPct,
            macroSplit: draft.macroSplit,
            manualDailyKcal: nil,
            manualMacrosG: nil,
            targetHistory: nil
        )
    }

    func age(on day: CalendarDay) -> Int? {
        dateOfBirth.date().flatMap { Age.years(bornOn: $0, on: day) }
    }

    func calculatedKcal(weightKg: Double?, on day: CalendarDay) -> Int? {
        weightKg
            .flatMap { DailyTarget.Inputs(profile: self, weightKg: $0, today: day) }
            .map(DailyTarget.kcal)
    }

    func target(weightKg: Double?, on day: CalendarDay) -> DayTarget? {
        guard let kcal = manualDailyKcal ?? calculatedKcal(weightKg: weightKg, on: day) else { return nil }
        let macros = manualMacrosG.map { MacroGrams(protein: $0.protein, fat: $0.fat, carbs: $0.carbs) }
        return DayTarget(kcal: kcal, macros: macros ?? .from(dailyKcal: Double(kcal), split: macroSplit))
    }
}

nonisolated extension DailyTarget.Inputs {
    init?(profile: PrivateProfile, weightKg: Double, today: CalendarDay) {
        guard let age = profile.age(on: today) else { return nil }
        self.init(
            sex: profile.sex,
            weightKg: weightKg,
            heightCm: profile.heightCm,
            age: age,
            activity: profile.activity,
            goal: profile.goal,
            deficitPct: profile.deficitPct
        )
    }
}
