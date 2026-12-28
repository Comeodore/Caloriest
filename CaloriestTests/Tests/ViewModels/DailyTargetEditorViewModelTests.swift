import XCTest
@testable import Caloriest

@MainActor
final class DailyTargetEditorViewModelTests: BaseTestCase {

    private let repository = MockProfileRepository()

    private func makeVM(
        sex: Sex = .male,
        initialKcal: Int = 2000,
        initialMacrosG: MacroTargetsG? = nil,
        maintenanceKcal: Int? = nil
    ) -> DailyTargetEditorViewModel {
        DailyTargetEditorViewModel(
            sex: sex,
            initialKcal: initialKcal,
            initialMacrosG: initialMacrosG,
            maintenanceKcal: maintenanceKcal,
            isManual: initialMacrosG != nil,
            repository: repository
        )
    }

    private func makeCustomVM(
        kcal: Int,
        protein: String? = nil,
        fat: String? = nil,
        carbs: String? = nil
    ) -> DailyTargetEditorViewModel {
        let vm = makeVM(initialKcal: kcal)
        vm.switchMode(to: .custom)
        for (macro, text) in [(Macro.protein, protein), (.fat, fat), (.carbs, carbs)] {
            guard let text else { continue }
            vm.setText(text, of: macro)
            vm.leave(macro)
        }
        return vm
    }

    private func assertGrams(
        _ vm: DailyTargetEditorViewModel,
        _ expected: (protein: Double, fat: Double, carbs: Double),
        file: StaticString = #filePath,
        line: UInt = #line
    ) throws {
        XCTAssertEqual(try XCTUnwrap(vm.grams(of: .protein)), expected.protein, accuracy: 0.001, "protein", file: file, line: line)
        XCTAssertEqual(try XCTUnwrap(vm.grams(of: .fat)), expected.fat, accuracy: 0.001, "fat", file: file, line: line)
        XCTAssertEqual(try XCTUnwrap(vm.grams(of: .carbs)), expected.carbs, accuracy: 0.001, "carbs", file: file, line: line)
    }

    func test_targetAbove9999_staysAsTyped_andCannotBeSaved() async {
        let vm = makeVM()
        vm.setTargetKcal(15_000)

        XCTAssertEqual(vm.targetKcal, 15_000)
        XCTAssertTrue(vm.isTooLarge)
        let saved = await vm.save(uid: "user")
        XCTAssertFalse(saved)
    }

    func test_newTarget_changesTheMacros_whileTheyAreCalculated() throws {
        let vm = makeVM(initialKcal: 2000)
        vm.setTargetKcal(1000)
        try assertGrams(vm, (1000 * 0.30 / 4, 1000 * 0.30 / 9, 1000 * 0.40 / 4))
    }

    func test_oneTypedMacro_leavesTheRestOfTheCaloriesToTheTwoOthers() async throws {
        let vm = makeCustomVM(kcal: 2410, protein: "150")

        XCTAssertEqual(vm.targetKcal, 2410)
        let left = 2410.0 - 4 * 150
        try assertGrams(vm, (150, left * 30 / 70 / 9, left * 40 / 70 / 4))
        XCTAssertFalse(vm.isTyped(.fat))
        XCTAssertFalse(vm.isTyped(.carbs))

        let saved = await vm.save(uid: "user")
        XCTAssertTrue(saved)
        XCTAssertEqual(repository.updateDailyTargetLastDailyKcal, 2410)
        let grams = try XCTUnwrap(repository.updateDailyTargetLastMacrosG)
        XCTAssertEqual(4 * grams.protein + 9 * grams.fat + 4 * grams.carbs, 2410, accuracy: 0.001)
    }

    func test_twoTypedMacros_leaveTheRemainderToTheThird_andFollowNewCalories() throws {
        let vm = makeCustomVM(kcal: 2410, protein: "150", fat: "70")
        try assertGrams(vm, (150, 70, 295))

        vm.setTargetKcal(2500)
        try assertGrams(vm, (150, 70, 317.5))
    }

    func test_threeTypedMacros_setTheCalories() throws {
        let vm = makeCustomVM(kcal: 2410, protein: "100", fat: "50.3", carbs: "200")

        XCTAssertEqual(vm.targetKcal, 1653, "4×100 + 9×50.3 + 4×200 = 1652.7")
        try assertGrams(vm, (100, 50.3, 200))
        XCTAssertNil(vm.problem)
    }

    func test_aTypedZero_isAValue() throws {
        let vm = makeCustomVM(kcal: 2000, protein: "150", carbs: "0")
        try assertGrams(vm, (150, 1400.0 / 9, 0))
    }

    func test_aClearedMacro_isCalculatedAgain_fromTheCaloriesBeforeItWasTouched() throws {
        let vm = makeCustomVM(kcal: 2000, protein: "150", fat: "60", carbs: "200")
        XCTAssertEqual(vm.targetKcal, 1940)

        for text in ["20", "2", ""] {
            vm.setText(text, of: .carbs)
        }
        vm.leave(.carbs)

        XCTAssertEqual(vm.targetKcal, 1940)
        XCTAssertFalse(vm.isTyped(.carbs))
        try assertGrams(vm, (150, 60, 200))
    }

    func test_typedMacrosOverTheCalories_calculateNothing_andCannotBeSaved() async {
        let vm = makeCustomVM(kcal: 2000, protein: "150", fat: "160")

        XCTAssertNil(vm.grams(of: .carbs), "4×150 + 9×160 = 2040")
        XCTAssertEqual(vm.problem, .macrosOverCalories(2000))
        XCTAssertEqual(vm.fieldToFix, .macro(.fat))
        let saved = await vm.save(uid: "user")
        XCTAssertFalse(saved)
        XCTAssertEqual(repository.updateDailyTargetCallCount, 0)
    }

    func test_customWithoutAMacro_cannotBeSaved() async {
        let vm = makeCustomVM(kcal: 2000)

        XCTAssertEqual(vm.problem, .noMacro)
        XCTAssertEqual(vm.fieldToFix, .macro(.protein))
        let saved = await vm.save(uid: "user")
        XCTAssertFalse(saved)
    }

    func test_caloriesTypedOverThreeTypedMacros_stayAsTyped_andScaleTheMacros() throws {
        let vm = makeCustomVM(kcal: 2000, protein: "120", fat: "50", carbs: "180")
        XCTAssertEqual(vm.targetKcal, 1650)

        for typed in [165, 16, 0, 2, 20, 200, 2000] {
            vm.setTargetKcal(typed)
            XCTAssertEqual(vm.targetKcal, typed)
        }
        vm.commitCalories()

        XCTAssertEqual(vm.targetKcal, 2000)
        try assertGrams(vm, (120.0 * 2000 / 1650, 50.0 * 2000 / 1650, 180.0 * 2000 / 1650))
    }

    func test_clearedCalories_withThreeTypedMacros_areTheirTotalAgain() throws {
        let vm = makeCustomVM(kcal: 2000, protein: "120", fat: "50", carbs: "180")
        for typed in [165, 16, 1, 0] {
            vm.setTargetKcal(typed)
        }
        try assertGrams(vm, (120, 50, 180))
        XCTAssertNil(vm.problem)

        vm.commitCalories()

        XCTAssertEqual(vm.targetKcal, 1650)
        XCTAssertFalse(vm.floorClamped)
        try assertGrams(vm, (120, 50, 180))
    }

    func test_clearedCalories_withTwoTypedMacros_cannotBeSaved() async {
        let vm = makeCustomVM(kcal: 2000, protein: "120", fat: "50")
        vm.setTargetKcal(0)
        vm.commitCalories()

        XCTAssertEqual(vm.targetKcal, 0)
        XCTAssertNil(vm.grams(of: .carbs))
        XCTAssertEqual(vm.problem, .noCalories)
        XCTAssertEqual(vm.fieldToFix, .calories)
        let saved = await vm.save(uid: "user")
        XCTAssertFalse(saved)
    }

    func test_caloriesBelowTheSafeMinimum_areRaised_andTheCalculatedMacrosFollow() throws {
        let vm = makeCustomVM(kcal: 2000, protein: "120", fat: "50")
        vm.setTargetKcal(1100)
        XCTAssertNil(vm.problem)

        vm.commitCalories()

        XCTAssertEqual(vm.targetKcal, 1500)
        XCTAssertTrue(vm.floorClamped)
        try assertGrams(vm, (120, 50, 142.5))
    }

    func test_caloriesBelowTheSafeMinimum_areRaisedFirst_andOnlyThenComparedWithTheMacros() {
        let vm = makeCustomVM(kcal: 2000, protein: "150", fat: "110")
        vm.setTargetKcal(1100)
        XCTAssertNil(vm.problem, "The first tap on Save raises the number.")

        vm.commitCalories()

        XCTAssertEqual(vm.targetKcal, 1500)
        XCTAssertEqual(vm.problem, .macrosOverCalories(1500), "4×150 + 9×110 = 1590")
    }

    func test_threeTypedMacrosBelowTheSafeMinimum_stayAsTyped_andCannotBeSaved_untilTheCaloriesAreRaised() async throws {
        let vm = makeCustomVM(kcal: 2000, protein: "150", fat: "60", carbs: "15")
        XCTAssertEqual(vm.targetKcal, 1200, "4×150 + 9×60 + 4×15")

        vm.commitCalories()
        XCTAssertEqual(vm.targetKcal, 1200)
        XCTAssertFalse(vm.floorClamped)
        XCTAssertEqual(vm.problem, .macrosBelowMinimum(1500))
        XCTAssertEqual(vm.fieldToFix, .macro(.carbs))
        let saved = await vm.save(uid: "user")
        XCTAssertFalse(saved)

        vm.setTargetKcal(1300)
        XCTAssertNil(vm.problem)
        vm.commitCalories()
        XCTAssertEqual(vm.targetKcal, 1500)
        XCTAssertTrue(vm.floorClamped)
        try assertGrams(vm, (187.5, 75, 18.75))
    }

    func test_auto_splitsTheTarget30_30_40_whateverTheGramsWere() async throws {
        let typed = makeCustomVM(kcal: 2000, protein: "200", fat: "50", carbs: "100")
        let stored = makeVM(initialKcal: 1650, initialMacrosG: MacroTargetsG(protein: 200, fat: 50, carbs: 100))
        XCTAssertEqual(stored.mode, .custom)

        for vm in [typed, stored] {
            vm.switchMode(to: .auto)

            XCTAssertEqual(vm.targetKcal, 1650, "4×200 + 9×50 + 4×100")
            try assertGrams(vm, (123.75, 55, 165))
            XCTAssertTrue(vm.hasChanges)
        }
        let saved = await stored.save(uid: "user")

        XCTAssertTrue(saved)
        XCTAssertEqual(repository.updateDailyTargetLastDailyKcal, 1650)
        XCTAssertEqual(repository.updateDailyTargetLastMacrosG, MacroTargetsG(protein: 123.75, fat: 55, carbs: 165))
    }

    func test_aTargetStoredWithTheAutoSplit_opensInAuto() {
        let saved = makeVM(initialKcal: 2380, initialMacrosG: MacroTargetsG(protein: 178.5, fat: 79.333, carbs: 238))
        let typedToOneDecimal = makeVM(initialKcal: 2380, initialMacrosG: MacroTargetsG(protein: 178.5, fat: 79.3, carbs: 238))

        for vm in [saved, typedToOneDecimal] {
            XCTAssertEqual(vm.mode, .auto)
            XCTAssertFalse(vm.hasChanges)
            XCTAssertFalse(vm.isCalculated, "It is still a target set by the user.")
        }
    }

    func test_aStoredCustomTarget_opensAsItIs_evenWhenItDisagreesWithItsMacros_andAgreesAfterTheFirstEdit() async {
        for storedKcal in [2110, 2370] {
            let vm = makeVM(initialKcal: storedKcal, initialMacrosG: MacroTargetsG(protein: 150, fat: 70, carbs: 220))
            XCTAssertEqual(vm.targetKcal, storedKcal, "The macros make 4×150 + 9×70 + 4×220 = 2110.")
            XCTAssertEqual(Macro.allCases.map(vm.text), ["150", "70", "220"])
            XCTAssertFalse(vm.hasChanges)
            XCTAssertNil(vm.problem)
            let saved = await vm.save(uid: "user")
            XCTAssertTrue(saved)
            XCTAssertEqual(repository.updateDailyTargetCallCount, 0)

            vm.setText("230", of: .carbs)

            XCTAssertEqual(vm.targetKcal, 2150)
            XCTAssertTrue(vm.hasChanges)
        }
    }

    func test_caloriesTooHighForTheGramFields_cannotBeSaved_andTheCursorGoesToTheLargeMacro() async {
        let vm = makeCustomVM(kcal: 2000, protein: "10")
        vm.setTargetKcal(9000)

        XCTAssertTrue(vm.macrosAreTooLarge, "(9000 - 40) × 4/7 / 4 = 1280 g of carbs")
        XCTAssertEqual(vm.fieldToFix, .macro(.carbs))
        let saved = await vm.save(uid: "user")
        XCTAssertFalse(saved)
        XCTAssertEqual(repository.updateDailyTargetCallCount, 0)
    }

    func test_macrosOverTheLargestTarget_cannotBeSaved_andTheCursorGoesToTheLastTypedOne() async {
        let vm = makeCustomVM(kcal: 2000, carbs: "999")
        for macro in [Macro.fat, .protein] {
            vm.setText("500", of: macro)
            vm.leave(macro)
        }

        XCTAssertEqual(vm.targetKcal, 10_496, "4×500 + 9×500 + 4×999")
        XCTAssertEqual(vm.fieldToFix, .macro(.protein))
        let saved = await vm.save(uid: "user")
        XCTAssertFalse(saved)
        XCTAssertEqual(repository.updateDailyTargetCallCount, 0)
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
        XCTAssertEqual(Macro.allCases.map(vm.share), [0, 0, 0])
    }

    func test_save_writesTheTargetAndTheMacrosAsSet() async throws {
        let vm = makeVM(initialKcal: 1830, initialMacrosG: MacroTargetsG(protein: 150, fat: 70, carbs: 150))
        vm.setText("180", of: .carbs)

        let result = await vm.save(uid: "user-1")

        XCTAssertTrue(result)
        XCTAssertFalse(vm.saving)
        XCTAssertFalse(vm.saveFailed)
        XCTAssertEqual(repository.updateDailyTargetCallCount, 1)
        XCTAssertEqual(repository.updateDailyTargetLastUid, "user-1")
        XCTAssertEqual(repository.updateDailyTargetLastDailyKcal, 1950, "4×150 + 9×70 + 4×180")
        XCTAssertEqual(repository.updateDailyTargetLastMacrosG, MacroTargetsG(protein: 150, fat: 70, carbs: 180))
        let split = try XCTUnwrap(repository.updateDailyTargetLastMacroSplit)
        XCTAssertEqual(split.protein, 600.0 / 1950.0, accuracy: 0.0001)
        XCTAssertEqual(split.fat, 630.0 / 1950.0, accuracy: 0.0001)
        XCTAssertEqual(split.carbs, 720.0 / 1950.0, accuracy: 0.0001)
    }

    func test_failedSave_isShown_andCanBeTriedAgain() async {
        repository.updateDailyTargetError = NSError(domain: "test.save", code: 1)
        let vm = DailyTargetEditorViewModel(
            sex: .male,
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

    func test_targetBelowTheSafeMinimum_isRaisedAndToldFirst_andSavedOnlyByTheNextTap() async {
        let vm = makeVM(initialKcal: 1900)
        vm.setTargetKcal(1400)

        let savedAtOnce = await vm.save(uid: "user-4")

        XCTAssertFalse(savedAtOnce, "The user has not seen the raised number yet.")
        XCTAssertEqual(vm.targetKcal, 1500, "The safe minimum of a man.")
        XCTAssertTrue(vm.floorClamped)
        XCTAssertEqual(repository.updateDailyTargetCallCount, 0)

        vm.floorClamped = false
        let saved = await vm.save(uid: "user-4")

        XCTAssertTrue(saved)
        XCTAssertEqual(repository.updateDailyTargetCallCount, 1)
        XCTAssertEqual(repository.updateDailyTargetLastDailyKcal, 1500)
        XCTAssertEqual(repository.updateDailyTargetLastMacrosG, MacroTargetsG(protein: 112.5, fat: 50, carbs: 150))
    }

    func test_hasChanges_onlyAfterTheTargetIsChanged() {
        let vm = makeVM(initialKcal: 2000)
        XCTAssertFalse(vm.hasChanges)

        vm.setTargetKcal(2300)

        XCTAssertTrue(vm.hasChanges)
    }
}
