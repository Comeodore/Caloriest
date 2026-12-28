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
    var calculatedForKg: Double?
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
            calculatedForKg: draft.currentKg,
            targetHistory: nil
        )
    }

    func age(on day: CalendarDay) -> Int? {
        dateOfBirth.date().flatMap { Age.years(bornOn: $0, on: day) }
    }

    var currentTarget: DayTarget? {
        guard let manualDailyKcal else { return targetHistory?.latest }
        let macros = manualMacrosG.map { MacroGrams(protein: $0.protein, fat: $0.fat, carbs: $0.carbs) }
        return DayTarget(kcal: manualDailyKcal, macros: macros ?? .from(dailyKcal: Double(manualDailyKcal), split: macroSplit))
    }

    func target(on day: CalendarDay, today: CalendarDay) -> DayTarget? {
        guard day < today else { return currentTarget }
        return targetHistory?.target(on: day) ?? currentTarget
    }

    func hasSameFormulaInputs(as other: PrivateProfile) -> Bool {
        sex == other.sex && dateOfBirth == other.dateOfBirth && heightCm == other.heightCm
            && activity == other.activity && goal == other.goal && deficitPct == other.deficitPct
    }

    func calculatedTargetInForce(on today: CalendarDay) -> CalculatedTarget? {
        guard manualDailyKcal == nil, let calculatedForKg, let kcal = currentTarget?.kcal else { return nil }
        let again = calculatedTarget(forKg: calculatedForKg, on: today)
        return CalculatedTarget(
            kcal: kcal,
            forKg: calculatedForKg,
            isRaisedToFloor: again?.kcal == kcal && again?.isRaisedToFloor == true
        )
    }

    func calculatedTarget(forKg kg: Double, on today: CalendarDay) -> CalculatedTarget? {
        DailyTarget.Inputs(profile: self, weightKg: kg, today: today).map { inputs in
            CalculatedTarget(
                kcal: DailyTarget.kcal(inputs),
                forKg: kg,
                isRaisedToFloor: DailyTarget.isRaisedToFloor(inputs)
            )
        }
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
