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

    func test_aStoredTargetOnTheWrongSide_savedFromTheGoalEditor_writesTheShownValue() throws {
        let vm = makeVM(weightKg: 74.5)

        vm.acceptShownTarget()
        let saved = vm.save(uid: "user")

        XCTAssertTrue(saved)
        let written = try XCTUnwrap(repository.updatedPlans.first?.plan)
        XCTAssertEqual(written.goal, .lose)
        XCTAssertEqual(try XCTUnwrap(written.targetKg), 74.4, accuracy: 0.0001)
    }

    func test_losingAtTheLowestWeight_cannotBeSavedFromTheGoalEditor() {
        let vm = makeVM(profile: .makeMockMaintain(), weightKg: 30)
        vm.draft.goal = .lose

        vm.acceptShownTarget()
        let saved = vm.save(uid: "user")

        XCTAssertFalse(saved)
        XCTAssertTrue(repository.updatedPlans.isEmpty)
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
}
