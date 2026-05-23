@preconcurrency import FirebaseFirestore
import Foundation

struct PrivateProfile: Codable, Equatable {
    @DocumentID var id: String?

    var sex: Sex
    var dateOfBirth: Timestamp
    var heightCm: Double
    var activity: ActivityLevel
    var goal: Goal

    var pacePerWeekKg: Double?

    var targetKg: Double?

    var deficitPct: Double?

    var macroSplit: MacroSplit

    @ServerTimestamp var updatedAt: Timestamp?
}

extension PrivateProfile {

    init(from draft: OnboardingDraftViewModel) {
        let sex = draft.sex ?? .preferNotToSay
        let dob = draft.dateOfBirth ?? Date()
        let heightCm = draft.heightCm ?? 0
        let activity = draft.activity ?? .moderate
        let goal = draft.goal ?? .maintain

        let pacePerWeekKg: Double? = (goal == .maintain) ? nil : draft.pacePerWeekKg
        let targetKg: Double? = (goal == .maintain) ? nil : draft.targetKg

        let deficitPct: Double?
        switch goal {
        case .maintain:
            deficitPct = nil
        case .lose, .gain:
            if let pace = pacePerWeekKg, let tdee = draft.tdee, tdee > 0 {
                let dailyDelta = pace * PaceKcal.kcalPerKg / 7.0
                let signed = goal == .lose ? -dailyDelta : dailyDelta
                deficitPct = signed / tdee
            } else {
                deficitPct = nil
            }
        }

        self.init(
            id: nil,
            sex: sex,
            dateOfBirth: Timestamp(date: dob),
            heightCm: heightCm,
            activity: activity,
            goal: goal,
            pacePerWeekKg: pacePerWeekKg,
            targetKg: targetKg,
            deficitPct: deficitPct,
            macroSplit: draft.macroSplit,
            updatedAt: nil
        )
    }
}
