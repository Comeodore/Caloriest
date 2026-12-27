import XCTest
@testable import Caloriest

@MainActor
final class DailyTargetEditorViewModelTests: BaseTestCase {

    private func makeVM(
        sex: Sex = .male,
        macroSplit: MacroSplit = .default,
        initialKcal: Int = 2000,
        initialMacrosG: MacroTargetsG? = nil,
        maintenanceKcal: Int? = nil
    ) -> DailyTargetEditorViewModel {
        DailyTargetEditorViewModel(
            sex: sex,
            macroSplit: macroSplit,
            initialKcal: initialKcal,
            initialMacrosG: initialMacrosG,
            maintenanceKcal: maintenanceKcal,
            repository: MockProfileRepository()
        )
    }

    func test_targetAbove9999_staysAsTyped_andCannotBeSaved() async {
        let vm = makeVM()
        vm.setTargetKcal(15_000)

        XCTAssertEqual(vm.targetKcal, 15_000)
        XCTAssertTrue(vm.isTooLarge)
        let saved = await vm.save(uid: "user")
        XCTAssertFalse(saved)
    }

    func test_newTarget_changesTheMacros_whileTheyAreCalculated() {
        let vm = makeVM(macroSplit: .default, initialKcal: 2000, initialMacrosG: nil)
        vm.setTargetKcal(1000)
        XCTAssertEqual(vm.protein, 1000.0 * 0.30 / 4.0, accuracy: 0.01,
                       "setTargetKcal rebalances the macros from the split when mode == .auto. Catches setTargetKcal " +
                           "in auto mode leaving stale grams from the previous kcal value.")
        XCTAssertEqual(vm.fat, 1000.0 * 0.30 / 9.0, accuracy: 0.01)
        XCTAssertEqual(vm.carbs, 1000.0 * 0.40 / 4.0, accuracy: 0.01)
    }

    func test_newTarget_leavesTheMacrosTheUserSet() {
        let macros = MacroTargetsG(protein: 120, fat: 50, carbs: 180)
        let vm = makeVM(initialMacrosG: macros)
        vm.setTargetKcal(3000)
        XCTAssertEqual(vm.protein, 120, accuracy: 0.001,
                       "Custom mode means the user owns exact grams — setTargetKcal must not silently overwrite " +
                           "them. Catches rebalanceFromSplit firing unconditionally regardless of mode.")
        XCTAssertEqual(vm.fat, 50, accuracy: 0.001)
        XCTAssertEqual(vm.carbs, 180, accuracy: 0.001)
    }

    func test_backToCalculatedMacros_countsThemFromTheTarget() {
        let defaultSplitMacrosAt2000Kcal = MacroTargetsG(
            protein: 2000.0 * 0.30 / 4.0,
            fat: 2000.0 * 0.30 / 9.0,
            carbs: 2000.0 * 0.40 / 4.0
        )
        let vm = makeVM(macroSplit: .default, initialKcal: 2000, initialMacrosG: defaultSplitMacrosAt2000Kcal)
        XCTAssertEqual(vm.mode, .custom)
        vm.setProtein(1)
        vm.setFat(1)
        vm.setCarbs(1)
        vm.switchMode(to: .auto)
        XCTAssertEqual(vm.mode, .auto)
        XCTAssertEqual(vm.protein, 2000.0 * 0.30 / 4.0, accuracy: 0.01,
                       "Switching to auto calls rebalanceFromSplit. The custom-mode grams were overwritten to " +
                           "(1,1,1) right before the mode switch; switching to auto must recompute from the VM's " +
                           "stored macroSplit (derived from the ORIGINAL default-split macros at init, since " +
                           "MacroMath.split(150,66.67,200) ≈ .default) at the CURRENT targetKcal=2000 — not leave " +
                           "the stale (1,1,1) values on screen. Catches switchMode(to: .auto) omitting its " +
                           "rebalanceFromSplit() call.")
        XCTAssertEqual(vm.fat, 2000.0 * 0.30 / 9.0, accuracy: 0.01)
        XCTAssertEqual(vm.carbs, 2000.0 * 0.40 / 4.0, accuracy: 0.01)
    }

    func test_targetFromMacros_isTheirCalories() {
        let vm = makeVM(sex: .male, initialKcal: 2000, initialMacrosG: MacroTargetsG(protein: 1, fat: 1, carbs: 1))
        vm.setProtein(100)
        vm.setFat(50)
        vm.setCarbs(200)
        vm.applyFromMacros()
        XCTAssertEqual(
            vm.targetKcal, 1650,
            "applyFromMacros snaps the target to 4p+9f+4c, then calls commitFloor. 4×100 + 9×50 + 4×200 = 1650, " +
                "which clears the male 1500 floor unclamped. Catches applyFromMacros using stale targetKcal instead " +
                "of the freshly-typed grams."
        )
        XCTAssertFalse(vm.floorClamped,
                       "1650 already clears the floor — commitFloor inside applyFromMacros must not raise the flag.")
    }

    func test_macroAbove999_9_staysAsTyped_andCannotBeSaved() {
        let vm = makeVM(initialMacrosG: MacroTargetsG(protein: 100, fat: 50, carbs: 150))
        vm.setFat(5000)

        XCTAssertEqual(vm.fat, 5000, accuracy: 0.0001)
        XCTAssertTrue(vm.macrosAreTooLarge)
    }

    func test_maintenanceDelta_isCountedFromTheRoundedMaintenance() {
        let cases: [(target: Int, tdee: Double, delta: Int)] = [
            (2380, 2801, -420),
            (1650, 1943, -290),
            (2080, 1943, 140)
        ]
        for (target, tdee, delta) in cases {
            let vm = makeVM(initialKcal: target, maintenanceKcal: DailyTarget.maintenanceKcal(tdee: tdee))
            XCTAssertEqual(vm.maintenanceDelta, delta, "target \(target), burned \(tdee)")
        }
    }

    func test_macroShares_areZero_whenAllMacrosAreZero() {
        let vm = makeVM(initialMacrosG: MacroTargetsG(protein: 0, fat: 0, carbs: 0))
        XCTAssertEqual(vm.proteinShare, 0, accuracy: 0.0001,
                       "'guard total > 0 else return 0' in the private share(of:) helper. Catches a division-by-zero " +
                           "producing NaN instead of the 0 fallback.")
        XCTAssertEqual(vm.fatShare, 0, accuracy: 0.0001)
        XCTAssertEqual(vm.carbsShare, 0, accuracy: 0.0001)
    }

    func test_save_writesTheTargetAndTheMacrosAsSet() async {
        let repository = MockProfileRepository()
        let vm = DailyTargetEditorViewModel(
            sex: .male,
            macroSplit: .default,
            initialKcal: 1900,
            initialMacrosG: MacroTargetsG(protein: 150, fat: 70, carbs: 150),
            maintenanceKcal: nil,
            repository: repository
        )
        vm.setTargetKcal(1800)
        XCTAssertEqual(vm.mode, .custom,
                       "Precondition: a non-nil initialMacrosG starts the editor in custom mode, so the " +
                           "150/70/150 grams are preserved verbatim rather than derived from .default.")

        let result = await vm.save(uid: "user-1")

        XCTAssertTrue(result,
                      "save() returns true on repository success. Catches the success path being mapped to false.")
        XCTAssertFalse(vm.saving,
                       "Saving must reset to false once the repository call settles. Catches the flag being left " +
                           "true after a successful save.")
        XCTAssertFalse(vm.saveFailed,
                       "A successful save must not leave saveFailed raised from a prior attempt.")
        XCTAssertEqual(repository.updateDailyTargetCallCount, 1,
                       "Catches save() calling the repository zero or multiple times.")
        XCTAssertEqual(repository.updateDailyTargetLastUid, "user-1",
                       "Catches the uid parameter being dropped or hardcoded.")
        XCTAssertEqual(repository.updateDailyTargetLastDailyKcal, 1800,
                       "1800 already clears the male 1500 floor — dailyKcal must be passed as the VM's " +
                           "current targetKcal, unmodified. Catches passing a stale or floor-clamped value " +
                           "when no clamp should have engaged.")
        let expectedMacrosG = MacroTargetsG(protein: 150, fat: 70, carbs: 150)
        XCTAssertEqual(repository.updateDailyTargetLastMacrosG, expectedMacrosG,
                       "macrosG must mirror the VM's live protein/fat/carbs grams exactly. " +
                           "Catches fields being swapped (e.g. fat/carbs transposed) or stale snapshot reuse.")
        XCTAssertNotNil(repository.updateDailyTargetLastMacroSplit)
        if let split = repository.updateDailyTargetLastMacroSplit {
            XCTAssertEqual(split.protein, 600.0 / 1830.0, accuracy: 0.0001,
                           "MacroMath.split(fromGramsProtein:150,fat:70,carbs:150): proteinKcal=600, " +
                               "fatKcal=630, carbsKcal=600, total=1830 → protein share = 600/1830 ≈ 0.32787. " +
                               "This deliberately differs from the VM's stored .default split (0.30/0.30/0.40) " +
                               "the constructor was seeded with — the assertion catches save() forwarding the " +
                               "STALE stored macroSplit field instead of re-deriving it from the current grams.")
            XCTAssertEqual(split.fat, 630.0 / 1830.0, accuracy: 0.0001,
                           "fat share = 630/1830 ≈ 0.34426, distinct from the stale .default's 0.30.")
            XCTAssertEqual(split.carbs, 600.0 / 1830.0, accuracy: 0.0001,
                           "carbs share = 600/1830 ≈ 0.32787, distinct from the stale .default's 0.40.")
        }
    }

    func test_failedSave_isShown_andCanBeTriedAgain() async {
        let repository = MockProfileRepository()
        repository.updateDailyTargetError = NSError(domain: "test.save", code: 1)
        let vm = DailyTargetEditorViewModel(
            sex: .male,
            macroSplit: .default,
            initialKcal: 1900,
            initialMacrosG: nil,
            maintenanceKcal: nil,
            repository: repository
        )
        vm.setTargetKcal(1800)

        let result = await vm.save(uid: "user-2")

        XCTAssertFalse(result,
                       "A thrown repository error must surface as a false return. Catches the error being swallowed " +
                           "and true returned anyway.")
        XCTAssertFalse(vm.saving,
                       "saving must reset to false on the error path too, not only on success. " +
                           "Catches the flag being stuck true after a thrown error.")
        XCTAssertTrue(vm.saveFailed,
                      "A thrown error must raise saveFailed so the UI can surface a retry affordance. Catches " +
                          "saveFailed never being set on the catch branch.")
        XCTAssertEqual(repository.updateDailyTargetCallCount, 1,
                       "The repository was still invoked exactly once before throwing.")
    }

    func test_targetBelowTheSafeMinimum_isRaisedBeforeItIsSaved_andTheUserIsTold() async throws {
        let repository = MockProfileRepository()
        let vm = DailyTargetEditorViewModel(
            sex: .male,
            macroSplit: .default,
            initialKcal: 1900,
            initialMacrosG: nil,
            maintenanceKcal: nil,
            repository: repository
        )
        vm.setTargetKcal(1400)

        let result = await vm.save(uid: "user-4")

        XCTAssertTrue(result,
                      "The repository still succeeds after the clamp — save() should not fail merely because " +
                          "it had to floor-clamp the value first.")
        XCTAssertTrue(vm.floorClamped,
                      "Safety floor: a target below the effective floor must be clamped UP before persisting, and " +
                          "floorClamped raised so the UI can show the one-time toast. Catches save() persisting the " +
                          "raw pre-clamp 1400 unflagged.")
        XCTAssertEqual(vm.targetKcal, 1500,
                       "KcalFloor.nhlbi(.male) = 1500 since no maintenanceKcal narrows it further; 1400 < 1500 " +
                           "clamps up to exactly the floor.")
        XCTAssertEqual(repository.updateDailyTargetLastDailyKcal, 1500,
                       "The repository must receive the CLAMPED 1500, never the pre-clamp 1400 the user had " +
                           "typed — persisting an unsafe value would defeat the floor entirely. " +
                           "Catches save() clamping the VM's local state but forwarding the stale pre-clamp " +
                           "kcal to the network call.")
        let expectedMacrosG = MacroTargetsG(
            protein: 1500.0 * 0.30 / 4.0,
            fat: 1500.0 * 0.30 / 9.0,
            carbs: 1500.0 * 0.40 / 4.0
        )
        let actualMacrosG = try XCTUnwrap(repository.updateDailyTargetLastMacrosG)
        XCTAssertEqual(actualMacrosG.protein, expectedMacrosG.protein, accuracy: 0.01,
                       "In auto mode save() calls rebalanceFromSplit() after the clamp. Auto-mode grams must be " +
                           "recomputed against the NEW clamped 1500 kcal (protein = 1500×0.30/4 = 112.5), not the " +
                           "stale grams derived from the pre-clamp 1400. Catches the clamp updating targetKcal but " +
                           "skipping the grams rebalance before the repository call reads protein/fat/carbs.")
        XCTAssertEqual(actualMacrosG.fat, expectedMacrosG.fat, accuracy: 0.01)
        XCTAssertEqual(actualMacrosG.carbs, expectedMacrosG.carbs, accuracy: 0.01)
    }

    func test_hasChanges_onlyAfterTheTargetIsChanged() {
        let vm = makeVM(initialKcal: 2000)
        XCTAssertFalse(vm.hasChanges)

        vm.setTargetKcal(2300)

        XCTAssertTrue(vm.hasChanges)
    }
}
