import XCTest
@testable import Caloriest

@MainActor
final class PlanEditorViewModelTests: BaseTestCase {

    private let repository = MockProfileRepository()

    private func makeVM(
        profile: PrivateProfile = .makeMock(),
        weightKg: Double? = 80
    ) -> PlanEditorViewModel {
        PlanEditorViewModel(profile: profile, weightKg: weightKg, repository: repository)
    }

    func test_savingWithoutAChange_writesNothing() {
        let vm = makeVM()
        XCTAssertFalse(vm.hasChanges)

        let saved = vm.save(uid: "user")

        XCTAssertTrue(saved)
        XCTAssertTrue(repository.updatedPlans.isEmpty)
    }

    func test_aNewActivity_isSaved_andTheRestStays() throws {
        let vm = makeVM()
        vm.draft.activity = .sedentary

        let saved = vm.save(uid: "user")

        XCTAssertTrue(saved)
        let written = try XCTUnwrap(repository.updatedPlans.first)
        XCTAssertEqual(written.uid, "user")
        XCTAssertEqual(written.plan.activity, .sedentary)
        XCTAssertEqual(written.plan.goal, .lose)
        XCTAssertEqual(written.plan.targetKg, 75)
        XCTAssertEqual(try XCTUnwrap(written.plan.deficitPct), -0.15, accuracy: 0.0001)
        XCTAssertFalse(written.resetsDailyTarget)
    }

    func test_losingWithoutAStoredTarget_aNewActivityWritesNoTarget() throws {
        let vm = makeVM(profile: .makeMock(targetKg: nil))
        vm.draft.activity = .light

        let saved = vm.save(uid: "user")

        XCTAssertTrue(saved)
        let written = try XCTUnwrap(repository.updatedPlans.first?.plan)
        XCTAssertEqual(written.activity, .light)
        XCTAssertEqual(written.goal, .lose)
        XCTAssertNil(written.targetKg)
    }

    func test_eachOpenedEditor_startsFromTheStoredProfile() throws {
        let profile = PrivateProfile.makeMock(activity: .moderate)
        let first = ProfileEditor.plan(.activity, profile: profile, weightKg: 80)
        let firstVM = try planViewModel(of: first)
        firstVM.draft.activity = .sedentary
        XCTAssertTrue(firstVM.hasChanges)

        let second = ProfileEditor.plan(.goal, profile: profile, weightKg: 80)
        let secondVM = try planViewModel(of: second)

        XCTAssertNotEqual(first.id, second.id)
        XCTAssertFalse(firstVM === secondVM)
        XCTAssertEqual(secondVM.draft.activity, .moderate)
        XCTAssertFalse(secondVM.hasChanges)
    }

    private func planViewModel(of editor: ProfileEditor) throws -> PlanEditorViewModel {
        var planVM: PlanEditorViewModel?
        if case let .plan(_, vm) = editor.content { planVM = vm }
        return try XCTUnwrap(planVM)
    }

    func test_keepingTheWeight_removesTargetAndPace() throws {
        let vm = makeVM()
        vm.draft.goal = .maintain

        _ = vm.save(uid: "user")

        let written = try XCTUnwrap(repository.updatedPlans.first?.plan)
        XCTAssertEqual(written.goal, .maintain)
        XCTAssertNil(written.targetKg)
        XCTAssertNil(written.deficitPct)
    }

    func test_switchingToGain_savesTheDefaultTarget_whenTheStoredOneIsNotAllowed() throws {
        let vm = makeVM()
        vm.draft.goal = .gain
        XCTAssertEqual(try XCTUnwrap(vm.draft.targetKg), 83, accuracy: 0.0001)

        vm.acceptShownTarget()
        let saved = vm.save(uid: "user")

        XCTAssertTrue(saved)
        let written = try XCTUnwrap(repository.updatedPlans.first?.plan)
        XCTAssertEqual(written.goal, .gain)
        XCTAssertEqual(try XCTUnwrap(written.targetKg), 83, accuracy: 0.0001)
    }

    func test_aStoredTargetOnTheWrongSide_isShownAsTheNearestAllowed_withoutAChange() throws {
        let vm = makeVM(weightKg: 74.5)

        XCTAssertEqual(try XCTUnwrap(vm.draft.targetKg), 74.4, accuracy: 0.0001)
        XCTAssertFalse(vm.hasChanges)
        XCTAssertTrue(repository.updatedPlans.isEmpty)
    }

    func test_aStoredTargetOnTheWrongSide_savedFromTheGoalEditor_writesTheShownValue() throws {
        let vm = makeVM(weightKg: 74.5)

        vm.acceptShownTarget()
        let saved = vm.save(uid: "user")

        XCTAssertTrue(saved)
        let written = try XCTUnwrap(repository.updatedPlans.first?.plan)
        XCTAssertEqual(written.goal, .lose)
        XCTAssertEqual(try XCTUnwrap(written.targetKg), 74.4, accuracy: 0.0001)
    }

    func test_backingOutOfTheLowTargetQuestion_leavesNoUnsavedChanges() throws {
        var profile = PrivateProfile.makeMock()
        profile.targetKg = 55
        let vm = makeVM(profile: profile, weightKg: 50)
        XCTAssertEqual(try XCTUnwrap(vm.draft.targetKg), 49.9, accuracy: 0.0001)
        XCTAssertFalse(vm.hasChanges)

        vm.acceptShownTarget()
        XCTAssertTrue(vm.targetNeedsConfirmation, "49.9 is below 56.7, the lowest healthy weight for 175 cm")

        XCTAssertFalse(vm.hasChanges)
        XCTAssertTrue(repository.updatedPlans.isEmpty)
    }

    func test_anAllowedStoredTarget_savedFromTheGoalEditorUnchanged_writesNothing() {
        let vm = makeVM()

        vm.acceptShownTarget()
        let saved = vm.save(uid: "user")

        XCTAssertTrue(saved)
        XCTAssertTrue(repository.updatedPlans.isEmpty)
    }

    func test_losingAtTheLowestWeight_cannotBeSavedFromTheGoalEditor() {
        let vm = makeVM(profile: .makeMockMaintain(), weightKg: 30)
        vm.draft.goal = .lose

        vm.acceptShownTarget()
        let saved = vm.save(uid: "user")

        XCTAssertFalse(saved)
        XCTAssertTrue(repository.updatedPlans.isEmpty)
    }

    func test_withoutAnyAllowedTarget_anotherEditorStillSaves_andLeavesTheStoredTarget() {
        let vm = makeVM(weightKg: 30)
        vm.draft.activity = .light

        let saved = vm.save(uid: "user")

        XCTAssertTrue(saved)
        XCTAssertEqual(repository.updatedPlans.first?.plan.activity, .light)
        XCTAssertEqual(repository.updatedPlans.first?.plan.targetKg, 75)
    }

    func test_aNewHeight_leavesAStoredTargetOnTheWrongSide() {
        let vm = makeVM(weightKg: 74.5)
        vm.draft.heightCm = 176

        let saved = vm.save(uid: "user")

        XCTAssertTrue(saved)
        XCTAssertEqual(repository.updatedPlans.first?.plan.heightCm, 176)
        XCTAssertEqual(repository.updatedPlans.first?.plan.targetKg, 75)
    }

    func test_afterTheTargetIsReached_otherAnswersCanStillBeChanged() {
        let vm = makeVM(weightKg: 74.5)
        vm.draft.activity = .light

        let saved = vm.save(uid: "user")

        XCTAssertTrue(saved)
        XCTAssertEqual(repository.updatedPlans.first?.plan.activity, .light)
        XCTAssertEqual(repository.updatedPlans.first?.plan.targetKg, 75)
    }

    func test_aTargetBelowTheHealthyRange_isAskedAboutOnce() {
        let vm = makeVM()
        vm.draft.targetKg = 50
        XCTAssertTrue(vm.targetNeedsConfirmation)

        var profile = PrivateProfile.makeMock()
        profile.targetKg = 50
        let unchanged = makeVM(profile: profile)
        unchanged.draft.activity = .active
        XCTAssertFalse(unchanged.targetNeedsConfirmation)
    }

    func test_aManualDailyTarget_isOnlyReplacedWhenTheUserWantsIt() throws {
        var profile = PrivateProfile.makeMock()
        profile.manualDailyKcal = 2100
        let vm = makeVM(profile: profile)
        XCTAssertEqual(vm.manualKcal, 2100)

        vm.usesCalculatedTarget = true
        XCTAssertTrue(vm.hasChanges)
        _ = vm.save(uid: "user")

        XCTAssertEqual(repository.updatedPlans.first?.resetsDailyTarget, true)
    }

    func test_withoutAnyWeight_theOtherAnswersCanStillBeChanged() {
        let vm = makeVM(weightKg: nil)
        vm.draft.heightCm = 176

        let saved = vm.save(uid: "user")

        XCTAssertTrue(saved)
        XCTAssertEqual(repository.updatedPlans.first?.plan.heightCm, 176)
    }
}
