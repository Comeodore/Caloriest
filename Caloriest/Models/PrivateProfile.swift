import CaloriestShared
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

        let targetKg: Double? = (goal == .maintain) ? nil : draft.targetKg

        let pacePerWeekKg: Double?
        let deficitPct: Double?
        switch goal {
        case .maintain:
            pacePerWeekKg = nil
            deficitPct = nil
        case .lose, .gain:
            if let tdee = draft.tdee, tdee > 0 {
                pacePerWeekKg = PaceKcal.pacePerWeekKg(fraction: draft.paceFraction, tdee: tdee)
                deficitPct = goal == .lose ? -draft.paceFraction : draft.paceFraction
            } else {
                pacePerWeekKg = nil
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
