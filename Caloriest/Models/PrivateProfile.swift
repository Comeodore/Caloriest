@preconcurrency import FirebaseFirestore
import Foundation

struct PrivateProfile: Codable, Equatable {

    @DocumentID var id: String?
    var sex: Sex
    var dateOfBirth: Timestamp
    var heightCm: Double
    var activity: ActivityLevel
    var goal: Goal
    var targetKg: Double?
    var deficitPct: Double?
    var macroSplit: MacroSplit
    var manualDailyKcal: Int?
    var manualMacrosG: MacroTargetsG?
    var targetHistory: TargetHistory?
    @ServerTimestamp var updatedAt: Timestamp?
}

extension PrivateProfile {

    init(from draft: OnboardingDraftViewModel) {
        let sex = draft.sex ?? .preferNotToSay
        let dob = draft.dateOfBirth ?? AppClock.now()
        let heightCm = draft.heightCm ?? 0
        let activity = draft.activity ?? .moderate
        let goal = draft.goal ?? .maintain

        let targetKg: Double? = (goal == .maintain) ? nil : draft.targetKg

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
            id: nil,
            sex: sex,
            dateOfBirth: Timestamp(date: dob),
            heightCm: heightCm,
            activity: activity,
            goal: goal,
            targetKg: targetKg,
            deficitPct: deficitPct,
            macroSplit: draft.macroSplit,
            manualDailyKcal: nil,
            manualMacrosG: nil,
            updatedAt: nil
        )
    }
}

extension PrivateProfile {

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

    func forecast(weightKg: Double?, on day: CalendarDay) -> PlanForecast? {
        guard let weightKg, let inputs = DailyTarget.Inputs(profile: self, weightKg: weightKg, today: day) else {
            return nil
        }
        return PlanForecast(
            dailyKcal: manualDailyKcal ?? DailyTarget.kcal(inputs),
            tdee: DailyTarget.tdee(inputs),
            currentKg: weightKg,
            targetKg: goal == .maintain ? nil : targetKg
        )
    }
}

extension DailyTarget.Inputs {

    init?(profile: PrivateProfile, weightKg: Double, today: CalendarDay) {
        guard let age = Age.years(bornOn: profile.dateOfBirth.dateValue(), on: today) else { return nil }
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
