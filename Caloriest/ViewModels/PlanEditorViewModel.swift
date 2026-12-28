import Foundation

@Observable
final nonisolated class PlanEditorViewModel {

    let draft: OnboardingDraftViewModel
    let manualKcal: Int?
    var usesCalculatedTarget: Bool = false

    private let profile: PrivateProfile
    private let inForce: CalculatedTarget?
    private let original: UserPlan?
    private let storedTargetKg: Double?
    private let openedTargetKg: Double?
    private var savesShownTarget: Bool = false
    private let repository: ProfileRepositoryProtocol

    init(
        profile: PrivateProfile,
        weightKg: Double?,
        repository: ProfileRepositoryProtocol = ProfileRepository()
    ) {
        let draft = OnboardingDraftViewModel()
        draft.sex = profile.sex
        draft.dateOfBirth = profile.dateOfBirth.date()
        draft.heightCm = profile.heightCm
        draft.currentKg = weightKg
        draft.activity = profile.activity
        draft.goal = profile.goal
        draft.targetKg = Self.shownTargetKg(profile: profile, weightKg: weightKg)
        if let deficitPct = profile.deficitPct {
            draft.paceFraction = abs(deficitPct)
        }
        self.draft = draft
        self.manualKcal = profile.manualDailyKcal
        self.profile = profile
        self.inForce = profile.calculatedTargetInForce(on: .today())
        self.original = UserPlan(draft: draft, targetKg: profile.targetKg)
        self.storedTargetKg = profile.targetKg
        self.openedTargetKg = draft.targetKg
        self.repository = repository
    }

    static func keepingWeight(
        _ weightKg: Double,
        profile: PrivateProfile,
        repository: ProfileRepositoryProtocol = ProfileRepository()
    ) -> PlanEditorViewModel {
        let editor = PlanEditorViewModel(profile: profile, weightKg: weightKg, repository: repository)
        editor.draft.goal = .maintain
        editor.usesCalculatedTarget = true
        return editor
    }

    var hasChanges: Bool {
        editedPlan != original || resetsDailyTarget
    }

    var calculatedKcal: Int? {
        isRecalculated ? draft.dailyKcal : profile.currentTarget?.kcal ?? draft.dailyKcal
    }

    var isRaisedToFloor: Bool {
        isRecalculated ? draft.floorEngaged : inForce?.isRaisedToFloor ?? draft.floorEngaged
    }

    var isRecalculated: Bool {
        guard manualKcal == nil else { return true }
        guard let planToSave, planToSave != original else { return false }
        return !profile.hasSameFormulaInputs(as: profile.applying(planToSave))
    }

    var recalculation: (before: CalculatedTarget, latestKg: Double)? {
        guard let inForce, let latestKg = draft.currentKg, latestKg != inForce.forKg else { return nil }
        return (inForce, latestKg)
    }

    var targetNeedsConfirmation: Bool {
        draft.targetIsBelowHealthy && savingChangesTarget
    }

    private var savingChangesTarget: Bool {
        planToSave?.goal != original?.goal || planToSave?.targetKg != original?.targetKg
    }

    private var targetIsUntouched: Bool {
        draft.goal == original?.goal && draft.targetKg == openedTargetKg
    }

    private var savesStoredTarget: Bool {
        targetIsUntouched && !savesShownTarget
    }

    private var editedPlan: UserPlan? {
        plan(keepingStoredTarget: targetIsUntouched)
    }

    private var planToSave: UserPlan? {
        plan(keepingStoredTarget: savesStoredTarget)
    }

    private var resetsDailyTarget: Bool {
        manualKcal != nil && usesCalculatedTarget
    }

    func acceptShownTarget() {
        savesShownTarget = true
    }

    func save(uid: String) -> Bool {
        guard let planToSave, savesStoredTarget || draft.noTargetText == nil else { return false }
        if planToSave != original || resetsDailyTarget {
            repository.updatePlan(
                uid: uid,
                plan: planToSave,
                calculatedForKg: draft.currentKg,
                resetsDailyTarget: resetsDailyTarget
            )
        }
        return true
    }

    private func plan(keepingStoredTarget: Bool) -> UserPlan? {
        UserPlan(draft: draft, targetKg: keepingStoredTarget ? storedTargetKg : draft.targetKg)
    }

    private static func shownTargetKg(profile: PrivateProfile, weightKg: Double?) -> Double? {
        guard let stored = profile.targetKg, let weightKg else { return profile.targetKg }
        return TargetWeight.nearest(to: stored, goal: profile.goal, currentKg: weightKg) ?? stored
    }
}
