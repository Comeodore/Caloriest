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
    var targetKg: Double?
    var deficitPct: Double?
    var macroSplit: MacroSplit
    var manualDailyKcal: Int?
    var manualMacrosG: MacroTargetsG?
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
