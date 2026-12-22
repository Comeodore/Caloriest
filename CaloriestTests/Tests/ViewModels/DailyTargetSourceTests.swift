import XCTest
@testable import Caloriest

@MainActor
final class DailyTargetSourceTests: BaseTestCase {

    private let repository = MockProfileRepository()

    private func makeVM(
        initialKcal: Int = 2380,
        manual: MacroTargetsG? = nil,
        calculatedKcal: Int? = 2380
    ) -> DailyTargetEditorViewModel {
        DailyTargetEditorViewModel(
            sex: .male,
            macroSplit: .default,
            initialKcal: initialKcal,
            initialMacrosG: manual,
            maintenanceKcal: 2800,
            calculatedKcal: calculatedKcal,
            isManual: manual != nil,
            repository: repository
        )
    }

    func test_savingAnUntouchedCalculatedTarget_writesNothing() async {
        let saved = await makeVM().save(uid: "user")

        XCTAssertTrue(saved)
        XCTAssertEqual(repository.updateDailyTargetCallCount, 0)
    }

    func test_savingAnUntouchedManualTarget_writesNothing() async {
        let saved = await makeVM(manual: MacroTargetsG(protein: 150, fat: 80, carbs: 260)).save(uid: "user")

        XCTAssertTrue(saved)
        XCTAssertEqual(repository.updateDailyTargetCallCount, 0)
        XCTAssertEqual(repository.resetDailyTargetUids, [])
    }

    func test_aTypedNumber_isSetByTheUser_untilItIsTypedBack() {
        let vm = makeVM()
        XCTAssertTrue(vm.isCalculated)

        vm.setTargetKcal(2400)
        XCTAssertFalse(vm.isCalculated)
        XCTAssertEqual(vm.calculatedKcalOnOffer, 2380)

        vm.setTargetKcal(2380)
        XCTAssertTrue(vm.isCalculated)
        XCTAssertNil(vm.calculatedKcalOnOffer)
    }

    func test_backToCalculated_removesTheManualNumbers() async {
        let vm = makeVM(initialKcal: 2100, manual: MacroTargetsG(protein: 150, fat: 80, carbs: 195))
        XCTAssertFalse(vm.isCalculated)

        vm.useCalculated()
        XCTAssertEqual(vm.targetKcal, 2380)
        XCTAssertEqual(vm.protein, 178.5, accuracy: 0.001)
        XCTAssertTrue(vm.isCalculated)

        let saved = await vm.save(uid: "user")
        XCTAssertTrue(saved)
        XCTAssertEqual(repository.resetDailyTargetUids, ["user"])
        XCTAssertEqual(repository.updateDailyTargetCallCount, 0)
    }

    func test_aManualTargetEqualToTheCalculatedOne_isStillSetByTheUser_andCanBeReset() async {
        let vm = makeVM(initialKcal: 2380, manual: MacroTargetsG(protein: 178.5, fat: 238.0 / 3, carbs: 238))
        XCTAssertFalse(vm.isCalculated)

        vm.useCalculated()
        _ = await vm.save(uid: "user")

        XCTAssertEqual(repository.resetDailyTargetUids, ["user"])
    }

    func test_anEmptyField_isRaisedToTheSafeMinimum_andSaysSo() {
        let vm = makeVM()
        vm.setTargetKcal(0)
        vm.commitFloor()

        XCTAssertEqual(vm.targetKcal, 1680)
        XCTAssertTrue(vm.raisedToFloor)
    }

    func test_anUntouchedNumberBelowTheMinimum_isNotChangedByLookingAtIt() {
        let vm = makeVM(initialKcal: 1500, manual: MacroTargetsG(protein: 100, fat: 50, carbs: 160))
        vm.commitFloor()

        XCTAssertEqual(vm.targetKcal, 1500)
    }
}
