import Foundation

nonisolated struct UserPlan: Equatable {

    let sex: Sex
    let dateOfBirth: Date
    let heightCm: Double
    let activity: ActivityLevel
    let goal: Goal
    let targetKg: Double?
    let deficitPct: Double?

    init?(draft: OnboardingDraftViewModel, targetKg: Double?) {
        guard let sex = draft.sex,
              let dateOfBirth = draft.dateOfBirth,
              let heightCm = draft.heightCm,
              let activity = draft.activity,
              let goal = draft.goal else { return nil }
        self.sex = sex
        self.dateOfBirth = dateOfBirth
        self.heightCm = heightCm
        self.activity = activity
        self.goal = goal
        self.targetKg = goal == .maintain ? nil : targetKg
        self.deficitPct = draft.deficitPct
    }
}
