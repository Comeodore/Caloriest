import XCTest
@testable import Caloriest

@MainActor
final class DailyTargetSourceTests: BaseTestCase {

    private let repository = MockProfileRepository()

    private func makeVM(
        initialKcal: Int = 2380,
        manual: MacroTargetsG? = nil,
        calculated: CalculatedTarget = CalculatedTarget(kcal: 2380, forKg: 84.2, isRaisedToFloor: false),
        forLatestWeight: CalculatedTarget? = nil
    ) -> DailyTargetEditorViewModel {
        DailyTargetEditorViewModel(
            sex: .male,
            initialKcal: initialKcal,
            initialMacrosG: manual,
            maintenanceKcal: 2800,
            calculated: calculated,
            calculatedForLatestWeight: forLatestWeight,
            isManual: manual != nil,
            repository: repository
        )
    }

    func test_savingAnUntouchedCalculatedTarget_writesNothing() async {
        let saved = await makeVM().save(uid: "user")

        XCTAssertTrue(saved)
        XCTAssertEqual(repository.updateDailyTargetCallCount, 0)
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

    func test_backToCalculated_removesTheManualNumbers() async throws {
        let vm = makeVM(initialKcal: 2100, manual: MacroTargetsG(protein: 150, fat: 80, carbs: 195))
        XCTAssertFalse(vm.isCalculated)

        vm.useCalculated()
        XCTAssertEqual(vm.targetKcal, 2380)
        XCTAssertEqual(try XCTUnwrap(vm.grams(of: .protein)), 178.5, accuracy: 0.001)
        XCTAssertTrue(vm.isCalculated)

        let saved = await vm.save(uid: "user")
        XCTAssertTrue(saved)
        XCTAssertEqual(repository.calculatedTargets.map(\.forKg), [84.2])
        XCTAssertEqual(repository.updateDailyTargetCallCount, 0)
    }

    func test_aManualTargetEqualToTheCalculatedOne_isStillSetByTheUser_andCanBeReset() async {
        let vm = makeVM(initialKcal: 2380, manual: MacroTargetsG(protein: 178.5, fat: 238.0 / 3, carbs: 238))
        XCTAssertFalse(vm.isCalculated)
        vm.setTargetKcal(2390)
        vm.setTargetKcal(2380)
        XCTAssertFalse(vm.isCalculated)

        vm.useCalculated()
        _ = await vm.save(uid: "user")

        XCTAssertEqual(repository.calculatedTargets.map(\.uid), ["user"])
    }

    func test_customOpensWithEmptyMacros_andGoingBackChangesNothing() async {
        let vm = makeVM()

        vm.switchMode(to: .custom)
        XCTAssertEqual(vm.targetKcal, 2380)
        XCTAssertEqual(Macro.allCases.compactMap(vm.grams), [])
        XCTAssertTrue(vm.isCalculated)
        XCTAssertFalse(vm.hasChanges)

        vm.switchMode(to: .auto)
        XCTAssertTrue(vm.isCalculated)
        XCTAssertFalse(vm.hasChanges)
        _ = await vm.save(uid: "user")
        XCTAssertEqual(repository.updateDailyTargetCallCount, 0)
    }

    func test_anEmptyField_isRaisedToTheSafeMinimum_andSaysSo() {
        let vm = makeVM()
        vm.setTargetKcal(0)
        vm.commitCalories()

        XCTAssertEqual(vm.targetKcal, 1680)
        XCTAssertTrue(vm.floorClamped)
    }

    func test_backToCalculated_afterANumberBelowTheMinimum_doesNotSayItWasRaised() {
        let vm = makeVM()
        vm.setTargetKcal(900)
        vm.commitCalories()
        XCTAssertTrue(vm.floorClamped)

        vm.useCalculated()

        XCTAssertEqual(vm.targetKcal, 2380)
        XCTAssertFalse(vm.floorClamped)
    }

    func test_backToACalculatedTargetThatIsTheSafeMinimum_saysSo() {
        let minimum = CalculatedTarget(kcal: 1500, forKg: 45, isRaisedToFloor: true)
        let vm = makeVM(initialKcal: 2100, manual: MacroTargetsG(protein: 150, fat: 80, carbs: 195), calculated: minimum)

        vm.useCalculated()

        XCTAssertEqual(vm.targetKcal, 1500)
        XCTAssertTrue(vm.floorClamped)
    }

    func test_backToTheTargetInForce_saysWhenItIsTheSafeMinimum() async {
        let today = CalendarDay.today()
        var profile = PrivateProfile.makeMock(sex: .female, heightCm: 155, activity: .sedentary, targetKg: 42, deficitPct: -0.2)
        profile.calculatedForKg = 45
        for (stored, isMinimum) in [(1200, true), (1300, false)] {
            profile.targetHistory = TargetHistory([today: .calculated(kcal: stored)])
            let vm = DailyTargetEditorViewModel(profile: profile, latestWeightKg: 45, today: today, repository: repository)
            vm.setTargetKcal(1400)

            vm.useCalculated()

            XCTAssertEqual(vm.targetKcal, stored)
            XCTAssertEqual(vm.floorClamped, isMinimum, "The plan gives less than 1200, the safe minimum of a woman.")
        }
    }

    func test_anUntouchedNumberBelowTheMinimum_isNotChangedByLookingAtIt() {
        let vm = makeVM(initialKcal: 1500, manual: MacroTargetsG(protein: 100, fat: 50, carbs: 160))
        vm.commitCalories()

        XCTAssertEqual(vm.targetKcal, 1500)
    }

    func test_recalculating_showsTheNewNumberAndTheOldOne_untilItIsSaved() async {
        let vm = makeVM(forLatestWeight: CalculatedTarget(kcal: 2310, forKg: 79.8, isRaisedToFloor: false))
        XCTAssertEqual(vm.recalculationKg, 79.8)

        vm.recalculate()

        XCTAssertEqual(vm.targetKcal, 2310)
        XCTAssertEqual(vm.calculatedForKg, 79.8)
        XCTAssertEqual(vm.kcalBefore, 2380)
        XCTAssertNil(vm.recalculationKg, "The button has done its work.")
        XCTAssertTrue(vm.hasChanges)
        XCTAssertTrue(repository.calculatedTargets.isEmpty)

        let saved = await vm.save(uid: "user")
        XCTAssertTrue(saved)
        XCTAssertEqual(repository.calculatedTargets.map(\.forKg), [79.8])
        XCTAssertEqual(repository.updateDailyTargetCallCount, 0)
    }

    func test_recalculatingToTheSameNumber_stillSavesTheWeight() async {
        let vm = makeVM(forLatestWeight: CalculatedTarget(kcal: 2380, forKg: 84.1, isRaisedToFloor: false))

        vm.recalculate()
        _ = await vm.save(uid: "user")

        XCTAssertEqual(repository.calculatedTargets.map(\.forKg), [84.1])
    }

    func test_recalculatingToTheSafeMinimum_saysSo() {
        let vm = makeVM(forLatestWeight: CalculatedTarget(kcal: 1500, forKg: 45, isRaisedToFloor: true))

        vm.recalculate()

        XCTAssertTrue(vm.floorClamped)
    }

    func test_nothingIsOfferedToRecalculate_forTheSameWeight_orForAManualTarget() {
        let same = CalculatedTarget(kcal: 2370, forKg: 84.2, isRaisedToFloor: false)
        let lighter = CalculatedTarget(kcal: 2310, forKg: 79.8, isRaisedToFloor: false)

        XCTAssertNil(makeVM(forLatestWeight: same).recalculationKg)
        XCTAssertNil(makeVM().recalculationKg, "No weigh-in.")
        let manual = makeVM(initialKcal: 2100, manual: MacroTargetsG(protein: 150, fat: 80, carbs: 195), forLatestWeight: lighter)
        XCTAssertNil(manual.recalculationKg)
    }
}
