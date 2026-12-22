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
            maintenanceKcal: maintenanceKcal
        )
    }

    func test_init_withoutInitialMacrosG_startsInAutoMode_expectedFromSpec() {
        let vm = makeVM(initialMacrosG: nil)
        XCTAssertEqual(vm.mode, .auto,
                       "Spec: 'no seam for custom macros supplied → auto mode, grams derived from split'. " +
                           "Catches the nil/non-nil branch being inverted.")
    }

    func test_init_withInitialMacrosG_startsInCustomMode_expectedFromSpec() {
        let macros = MacroTargetsG(protein: 120, fat: 50, carbs: 180)
        let vm = makeVM(initialMacrosG: macros)
        XCTAssertEqual(vm.mode, .custom,
                       "Spec: a persisted manualMacrosG implies the user previously customized macros — " +
                           "the editor must reopen in custom mode. Catches always-defaulting to .auto.")
        XCTAssertEqual(vm.protein, 120, accuracy: 0.001)
        XCTAssertEqual(vm.fat, 50, accuracy: 0.001)
        XCTAssertEqual(vm.carbs, 180, accuracy: 0.001)
    }

    func test_init_withoutInitialMacrosG_derivesGramsFromSplitAndInitialKcal_expectedFromSpec() {
        let vm = makeVM(macroSplit: .default, initialKcal: 1650, initialMacrosG: nil)
        XCTAssertEqual(vm.protein, 1650.0 * 0.30 / 4.0, accuracy: 0.01,
                       "MacroGrams.from(dailyKcal:split:) per caloriest-bmr-math §5: protein = kcal×share/4. " +
                           "Catches auto-mode init skipping the grams derivation.")
        XCTAssertEqual(vm.fat, 1650.0 * 0.30 / 9.0, accuracy: 0.01,
                       "fat = kcal×share/9.")
        XCTAssertEqual(vm.carbs, 1650.0 * 0.40 / 4.0, accuracy: 0.01,
                       "carbs = kcal×share/4.")
    }

    func test_init_clampsInitialKcalToZeroLowerBound_expectedFromSpec() {
        let vm = makeVM(initialKcal: -500)
        XCTAssertEqual(vm.targetKcal, 0,
                       "Spec: targetKcal clamps to 0…maxKcal(9999) even on init. " +
                           "Catches a missing clamp on the constructor path (only wired into setTargetKcal).")
    }

    func test_init_clampsInitialKcalToMaxKcalUpperBound_expectedFromSpec() {
        let vm = makeVM(initialKcal: 50_000)
        XCTAssertEqual(vm.targetKcal, DailyTargetEditorViewModel.maxKcal,
                       "Spec: upper clamp is maxKcal = 9999 (CLAUDE.md §6 numeric-input caps convention). " +
                           "Catches an off-by-one or a stale cap value.")
    }

    func test_setTargetKcal_belowZero_clampsToZero_expectedFromSpec() {
        let vm = makeVM()
        vm.setTargetKcal(-50)
        XCTAssertEqual(vm.targetKcal, 0,
                       "Spec: 'clamps 0…maxKcal'. Catches a one-sided clamp that only enforces the upper bound.")
    }

    func test_setTargetKcal_above9999_staysAsTyped_andCannotBeSaved() async {
        let vm = makeVM()
        vm.setTargetKcal(15_000)

        XCTAssertEqual(vm.targetKcal, 15_000)
        XCTAssertTrue(vm.isTooLarge)
        let saved = await vm.save(uid: "user")
        XCTAssertFalse(saved)
    }

    func test_setTargetKcal_atExactly9999_isNotClamped_boundaryJustInside_expectedFromSpec() {
        let vm = makeVM()
        vm.setTargetKcal(9999)
        XCTAssertEqual(vm.targetKcal, 9999,
                       "9999 is the inclusive cap — must pass through unchanged, not be rejected as over-limit. " +
                           "Catches an off-by-one using '< maxKcal' instead of '<= maxKcal'.")
    }

    func test_setTargetKcal_inAutoMode_rebalancesGramsFromSplit_expectedFromSpec() {
        let vm = makeVM(macroSplit: .default, initialKcal: 2000, initialMacrosG: nil)
        vm.setTargetKcal(1000)
        XCTAssertEqual(vm.protein, 1000.0 * 0.30 / 4.0, accuracy: 0.01,
                       "Spec: 'rebalances macros from split when mode==auto'. " +
                           "Catches setTargetKcal in auto mode leaving stale grams from the previous kcal value.")
        XCTAssertEqual(vm.fat, 1000.0 * 0.30 / 9.0, accuracy: 0.01)
        XCTAssertEqual(vm.carbs, 1000.0 * 0.40 / 4.0, accuracy: 0.01)
    }

    func test_setTargetKcal_inCustomMode_doesNotRebalanceGrams_expectedFromSpec() {
        let macros = MacroTargetsG(protein: 120, fat: 50, carbs: 180)
        let vm = makeVM(initialMacrosG: macros)
        vm.setTargetKcal(3000)
        XCTAssertEqual(vm.protein, 120, accuracy: 0.001,
                       "Spec: custom mode means the user owns exact grams — setTargetKcal must not silently " +
                           "overwrite them. Catches rebalanceFromSplit firing unconditionally regardless of mode.")
        XCTAssertEqual(vm.fat, 50, accuracy: 0.001)
        XCTAssertEqual(vm.carbs, 180, accuracy: 0.001)
    }

    func test_commitFloor_maleNoMaintenance_belowNhlbiFloor_clampsUpTo1500_expectedFromSpec() {
        let vm = makeVM(sex: .male, initialKcal: 2000, maintenanceKcal: nil)
        vm.setTargetKcal(1400)
        vm.commitFloor()
        XCTAssertEqual(vm.targetKcal, 1500,
                       "Spec: floor = KcalFloor.nhlbi(.male) = 1500 (caloriest-bmr-math §4) when no " +
                           "maintenanceKcal is present. 1400 < 1500 must clamp up. " +
                           "Catches the floor computation using the female/preferNotToSay constant (1200) for male.")
        XCTAssertTrue(vm.floorClamped,
                      "Spec: 'commitFloor … sets floorClamped'. Catches the flag not being raised.")
    }

    func test_commitFloor_maleWithMaintenance2759_usesEffectiveTdeeRelativeFloor1655_expectedFromSpec() {
        let vm = makeVM(sex: .male, initialKcal: 2000, maintenanceKcal: 2759)
        vm.setTargetKcal(1600)
        vm.commitFloor()
        XCTAssertEqual(vm.targetKcal, 1655,
                       "Spec: KcalFloor.effective(.male, tdee: 2759) = max(1500, round(2759×0.6)) = " +
                           "max(1500, 1655) = 1655 (caloriest-bmr-math §4 TDEE-relative half). 1600 < 1655 clamps up. " +
                           "Catches floorKcal falling back to the flat NHLBI constant instead of the TDEE-relative " +
                           "figure when maintenanceKcal is present.")
        XCTAssertTrue(vm.floorClamped)
    }

    func test_commitFloor_aboveFloor_doesNotClampOrSetFlag_expectedFromSpec() {
        let vm = makeVM(sex: .male, initialKcal: 2200, maintenanceKcal: nil)
        vm.commitFloor()
        XCTAssertEqual(vm.targetKcal, 2200,
                       "2200 already clears the 1500 floor — commitFloor must be a no-op. " +
                           "Catches commitFloor unconditionally overwriting targetKcal with the floor value.")
        XCTAssertFalse(vm.floorClamped,
                       "Catches floorClamped being raised even when no clamping occurred.")
    }

    func test_commitFloor_exactlyAtFloor_doesNotClampOrSetFlag_boundary_expectedFromSpec() {
        let vm = makeVM(sex: .male, initialKcal: 1500, maintenanceKcal: nil)
        vm.commitFloor()
        XCTAssertEqual(vm.targetKcal, 1500,
                       "Spec guard is 'targetKcal < floor' (strict) — exactly-at-floor must not re-clamp. " +
                           "Catches a '<=' comparison that would spuriously flag an already-valid value.")
        XCTAssertFalse(vm.floorClamped,
                       "Catches the strict/non-strict comparison being flipped, which would falsely raise the flag.")
    }

    func test_commitFloor_femaleNoMaintenance_usesNhlbiFloor1200_expectedFromSpec() {
        let vm = makeVM(sex: .female, initialKcal: 2000, maintenanceKcal: nil)
        vm.setTargetKcal(1000)
        vm.commitFloor()
        XCTAssertEqual(vm.targetKcal, 1200,
                       "Spec: KcalFloor.nhlbi(.female) = 1200 (caloriest-bmr-math §4). " +
                           "Catches female routed through the male 1500 constant.")
        XCTAssertTrue(vm.floorClamped)
    }

    func test_commitFloor_inAutoMode_rebalancesGramsToClampedKcal_expectedFromSpec() {
        let vm = makeVM(sex: .male, macroSplit: .default, initialKcal: 2000, initialMacrosG: nil, maintenanceKcal: nil)
        vm.setTargetKcal(1400)
        vm.commitFloor()
        XCTAssertEqual(vm.targetKcal, 1500)
        XCTAssertEqual(vm.protein, 1500.0 * 0.30 / 4.0, accuracy: 0.01,
                       "Spec: floor clamp in auto mode must rebalance grams to the NEW clamped kcal, not leave " +
                           "grams derived from the pre-clamp value. Catches commitFloor skipping rebalanceFromSplit.")
    }

    func test_switchMode_toAuto_rebalancesGramsFromSplitAtCurrentTargetKcal_expectedFromSpec() {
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
                       "Spec: 'auto → rebalanceFromSplit'. The custom-mode grams were overwritten to (1,1,1) " +
                           "right before the mode switch; switching to auto must recompute from the VM's " +
                           "stored macroSplit (derived from the ORIGINAL default-split macros at init, since " +
                           "MacroMath.split(150,66.67,200) ≈ .default) at the CURRENT targetKcal=2000 — not " +
                           "leave the stale (1,1,1) values on screen. " +
                           "Catches switchMode(to: .auto) omitting its rebalanceFromSplit() call.")
        XCTAssertEqual(vm.fat, 2000.0 * 0.30 / 9.0, accuracy: 0.01)
        XCTAssertEqual(vm.carbs, 2000.0 * 0.40 / 4.0, accuracy: 0.01)
    }

    func test_switchMode_toCustom_preservesCurrentGramsUnchanged_expectedFromSpec() {
        let vm = makeVM(macroSplit: .default, initialKcal: 2000, initialMacrosG: nil)
        let proteinBefore = vm.protein
        let fatBefore = vm.fat
        let carbsBefore = vm.carbs
        vm.switchMode(to: .custom)
        XCTAssertEqual(vm.mode, .custom)
        XCTAssertEqual(vm.protein, proteinBefore, accuracy: 0.0001,
                       "Spec lists no custom-mode side effect on switchMode — entering custom must freeze " +
                           "the grams as-is for manual editing. Catches an unwanted rebalance firing on entry.")
        XCTAssertEqual(vm.fat, fatBefore, accuracy: 0.0001)
        XCTAssertEqual(vm.carbs, carbsBefore, accuracy: 0.0001)
    }

    func test_switchMode_toSameModeAsCurrent_isNoOp_expectedFromSpec() {
        let vm = makeVM(macroSplit: .default, initialKcal: 2000, initialMacrosG: nil)
        vm.setProtein(999)
        vm.switchMode(to: .auto)
        XCTAssertEqual(vm.protein, 999, accuracy: 0.0001,
                       "Spec: 'guard newMode != mode else return' — switching to the mode already active must " +
                           "not trigger a rebalance. Catches the guard being dropped, which would silently " +
                           "overwrite a value the user just set.")
    }

    func test_applyFromMacros_snapsTargetKcalToFourNineFourSum_expectedFromSpec() {
        let vm = makeVM(sex: .male, initialKcal: 2000, initialMacrosG: MacroTargetsG(protein: 1, fat: 1, carbs: 1))
        vm.setProtein(100)
        vm.setFat(50)
        vm.setCarbs(200)
        vm.applyFromMacros()
        XCTAssertEqual(
            vm.targetKcal, 1650,
            "Spec: applyFromMacros = 'snaps target to 4p+9f+4c then commitFloor'. " +
                "4×100 + 9×50 + 4×200 = 1650, which clears the male 1500 floor unclamped. " +
                "Catches applyFromMacros using stale targetKcal instead of the freshly-typed grams."
        )
        XCTAssertFalse(vm.floorClamped,
                       "1650 already clears the floor — commitFloor inside applyFromMacros must not raise the flag.")
    }

    func test_applyFromMacros_belowFloor_alsoAppliesFloorClamp_expectedFromSpec() {
        let vm = makeVM(sex: .male, initialKcal: 2000, initialMacrosG: MacroTargetsG(protein: 1, fat: 1, carbs: 1))
        vm.setProtein(50)
        vm.setFat(10)
        vm.setCarbs(50)
        vm.applyFromMacros()
        XCTAssertEqual(
            50.0 * 4 + 10.0 * 9 + 50.0 * 4, 490.0, accuracy: 0.001,
            "Sanity pre-check of the hand-derived macro-kcal sum before floor clamping is applied."
        )
        XCTAssertEqual(vm.targetKcal, 1500,
                       "Spec: 4×50+9×10+4×50 = 490, well under the male 1500 floor; " +
                           "applyFromMacros calls commitFloor immediately after the snap, so the visible " +
                           "targetKcal must be the CLAMPED 1500, not the raw 490. " +
                           "Catches applyFromMacros skipping its commitFloor call.")
        XCTAssertTrue(vm.floorClamped)
    }

    func test_setProtein_clampsToZeroLowerBound_expectedFromSpec() {
        let vm = makeVM(initialMacrosG: MacroTargetsG(protein: 100, fat: 50, carbs: 150))
        vm.setProtein(-10)
        XCTAssertEqual(vm.protein, 0, accuracy: 0.0001,
                       "Spec: numeric macro-gram fields clamp at 0 lower bound (CLAUDE.md §6 numeric-input rule). " +
                           "Catches a missing lower clamp letting a negative gram value through.")
    }

    func test_setFat_above999_9_staysAsTyped_andCannotBeSaved() {
        let vm = makeVM(initialMacrosG: MacroTargetsG(protein: 100, fat: 50, carbs: 150))
        vm.setFat(5000)

        XCTAssertEqual(vm.fat, 5000, accuracy: 0.0001)
        XCTAssertTrue(vm.macrosAreTooLarge)
    }

    func test_floorKcal_withoutMaintenance_returnsFlatNhlbiValue_expectedFromSpec() {
        let vm = makeVM(sex: .female, maintenanceKcal: nil)
        XCTAssertEqual(vm.floorKcal, 1200,
                       "Spec: 'Floor = … KcalFloor.nhlbi(sex) [when no maintenanceKcal]'. " +
                           "Catches floorKcal always routing through KcalFloor.effective even without a TDEE.")
    }

    func test_floorKcal_withMaintenance_returnsEffectiveTdeeRelativeValue_expectedFromSpec() {
        let vm = makeVM(sex: .male, maintenanceKcal: 2759)
        XCTAssertEqual(vm.floorKcal, 1655,
                       "Spec: 'Floor = KcalFloor.effective(sex, tdee: maintenance) when maintenanceKcal present'. " +
                           "max(1500, round(2759×0.6)) = max(1500,1655) = 1655. " +
                           "Catches floorKcal ignoring the injected maintenanceKcal.")
    }

    func test_maintenanceDelta_isTargetMinusMaintenance_expectedFromSpec() {
        let vm = makeVM(initialKcal: 1800, maintenanceKcal: 2200)
        XCTAssertEqual(vm.maintenanceDelta, -400,
                       "1800 − 2200 = −400 (a 400 kcal deficit vs. maintenance). " +
                           "Catches the subtraction operands being swapped (would report +400).")
    }

    func test_maintenanceDelta_isNil_whenNoMaintenanceKcal_expectedFromSpec() {
        let vm = makeVM(initialKcal: 1800, maintenanceKcal: nil)
        XCTAssertNil(vm.maintenanceDelta,
                     "Without a maintenance baseline there is nothing to delta against. " +
                         "Catches maintenanceDelta defaulting to 0 instead of nil, which would misleadingly " +
                         "imply the target exactly matches maintenance.")
    }

    func test_proteinShare_fatShare_carbsShare_sumToOne_expectedFromSpec() {
        let vm = makeVM(initialMacrosG: MacroTargetsG(protein: 100, fat: 50, carbs: 200))
        let sum = vm.proteinShare + vm.fatShare + vm.carbsShare
        XCTAssertEqual(sum, 1.0, accuracy: 0.0001,
                       "The three kcal-shares of the same macro total must sum to 1.0 " +
                           "(same MacroMath.split invariant surfaced through the VM). " +
                           "Catches one share computed against a mismatched or stale total.")
    }

    func test_proteinShare_isZero_whenAllMacrosAreZero_zeroTotalBoundary_expectedFromSpec() {
        let vm = makeVM(initialMacrosG: MacroTargetsG(protein: 0, fat: 0, carbs: 0))
        XCTAssertEqual(vm.proteinShare, 0, accuracy: 0.0001,
                       "Spec: 'guard total > 0 else return 0' in the private share(of:) helper. " +
                           "Catches a division-by-zero producing NaN instead of the documented 0 fallback.")
        XCTAssertEqual(vm.fatShare, 0, accuracy: 0.0001)
        XCTAssertEqual(vm.carbsShare, 0, accuracy: 0.0001)
    }

    func test_fromMacrosKcal_roundsToNearestInt_ofFourNineFourSum_expectedFromSpec() {
        let vm = makeVM(initialMacrosG: MacroTargetsG(protein: 100, fat: 50, carbs: 200))
        XCTAssertEqual(vm.fromMacrosKcal, 1650,
                       "4×100 + 9×50 + 4×200 = 1650.0, rounds to 1650 exactly. " +
                           "Catches fromMacrosKcal using a different Atwater factor set than MacroMath.kcal.")
    }

    func test_save_happyPath_callsUpdateDailyTargetWithCurrentStateArgs_expectedFromSpec() async {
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
                      "Spec: save() returns true on repository success. " +
                          "Catches the success path being mapped to false.")
        XCTAssertFalse(vm.saving,
                       "Spec: saving must reset to false once the repository call settles. " +
                           "Catches the flag being left true after a successful save.")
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

    func test_save_repositoryThrows_setsSaveFailedAndReturnsFalse_expectedFromSpec() async {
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
                       "Spec: a thrown repository error must surface as a false return. " +
                           "Catches the error being swallowed and true returned anyway.")
        XCTAssertFalse(vm.saving,
                       "saving must reset to false on the error path too, not only on success. " +
                           "Catches the flag being stuck true after a thrown error.")
        XCTAssertTrue(vm.saveFailed,
                      "Spec: a thrown error must raise saveFailed so the UI can surface a retry affordance. " +
                          "Catches saveFailed never being set on the catch branch.")
        XCTAssertEqual(repository.updateDailyTargetCallCount, 1,
                       "The repository was still invoked exactly once before throwing.")
    }

    func test_save_whileAlreadySaving_returnsFalseImmediately_doesNotCallRepositoryAgain_expectedFromSpec() async {
        let repository = MockProfileRepository()
        let vm = DailyTargetEditorViewModel(
            sex: .male,
            macroSplit: .default,
            initialKcal: 1800,
            initialMacrosG: nil,
            maintenanceKcal: nil,
            repository: repository
        )
        vm.saving = true

        let result = await vm.save(uid: "user-3")

        XCTAssertFalse(result,
                       "Spec: 'guard !saving else { return false }' — a re-entrant call while a save is " +
                           "already in flight must bail out immediately. " +
                           "Catches the re-entrancy guard being dropped or inverted.")
        XCTAssertEqual(repository.updateDailyTargetCallCount, 0,
                       "The guard must short-circuit BEFORE touching the repository at all. " +
                           "Catches the guard checking saving but still calling the repository underneath it.")
        XCTAssertTrue(vm.saving,
                      "The guard clause returns early without resetting saving — it is not this call's " +
                          "flag to clear since it never started a new save attempt.")
    }

    func test_save_belowFloor_clampsKcalBeforePersisting_repositoryReceivesClampedValue_expectedFromSpec() async throws {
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
                      "Spec (CLAUDE.md §7.4 honest-numbers rule): a target below the effective floor must be " +
                          "silently clamped UP before persisting, and floorClamped raised so the UI can show " +
                          "the one-time toast. Catches save() persisting the raw pre-clamp 1400 unflagged.")
        XCTAssertEqual(vm.targetKcal, 1500,
                       "KcalFloor.nhlbi(.male) = 1500 (caloriest-bmr-math §4) since no maintenanceKcal narrows " +
                           "it further; 1400 < 1500 clamps up to exactly the floor.")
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
                       "Spec: 'if mode == .auto, rebalanceFromSplit()' after the clamp. Auto-mode grams must " +
                           "be recomputed against the NEW clamped 1500 kcal (protein = 1500×0.30/4 = 112.5), " +
                           "not the stale grams derived from the pre-clamp 1400. " +
                           "Catches the clamp updating targetKcal but skipping the grams rebalance before the " +
                           "repository call reads protein/fat/carbs.")
        XCTAssertEqual(actualMacrosG.fat, expectedMacrosG.fat, accuracy: 0.01)
        XCTAssertEqual(actualMacrosG.carbs, expectedMacrosG.carbs, accuracy: 0.01)
    }

    func test_hasChanges_onlyAfterTheTargetIsChanged() {
        let vm = makeVM(initialKcal: 2000)
        XCTAssertFalse(vm.hasChanges)

        vm.setTargetKcal(2300)

        XCTAssertTrue(vm.hasChanges)
    }

    func test_hasChanges_isFalseAgain_whenTheOldTargetIsTypedBack() {
        let vm = makeVM(initialKcal: 2000, initialMacrosG: MacroTargetsG(protein: 150, fat: 67, carbs: 200))
        vm.setTargetKcal(2300)

        vm.setTargetKcal(2000)

        XCTAssertFalse(vm.hasChanges)
    }
}
