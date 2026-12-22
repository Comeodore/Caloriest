import FirebaseCore
import Foundation

@Observable
final nonisolated class PlanEditorViewModel {

    let draft: OnboardingDraftViewModel
    let manualKcal: Int?
    var usesCalculatedTarget: Bool = false

    private let original: UserPlan?
    private let repository: ProfileRepositoryProtocol

    init(
        profile: PrivateProfile,
        weightKg: Double?,
        repository: ProfileRepositoryProtocol = ProfileRepository()
    ) {
        let draft = OnboardingDraftViewModel()
        draft.sex = profile.sex
        draft.dateOfBirth = profile.dateOfBirth.dateValue()
        draft.heightCm = profile.heightCm
        draft.currentKg = weightKg
        draft.activity = profile.activity
        draft.goal = profile.goal
        draft.targetKg = profile.targetKg
        if let deficitPct = profile.deficitPct {
            draft.paceFraction = abs(deficitPct)
        }
        self.draft = draft
        self.manualKcal = profile.manualDailyKcal
        self.original = UserPlan(draft: draft)
        self.repository = repository
    }

    var hasChanges: Bool {
        UserPlan(draft: draft) != original || resetsDailyTarget
    }

    var targetNeedsConfirmation: Bool {
        draft.targetIsBelowHealthy && targetIsChanged
    }

    private var targetIsChanged: Bool {
        draft.goal != original?.goal || draft.targetKg != original?.targetKg
    }

    private var resetsDailyTarget: Bool {
        manualKcal != nil && usesCalculatedTarget
    }

    func save(uid: String) -> Bool {
        guard draft.targetProblem == nil || !targetIsChanged, let plan = UserPlan(draft: draft) else { return false }
        if hasChanges {
            repository.updatePlan(uid: uid, plan: plan, resetsDailyTarget: resetsDailyTarget)
        }
        return true
    }
}
