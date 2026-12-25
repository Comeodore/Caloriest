import UIKit
import XCTest
@testable import Caloriest

@MainActor
final class RecipeDraftViewModelTests: BaseTestCase {

    private func makeVM(
        repo: MockDishRepository = MockDishRepository(),
        imageRepo: MockRecipeImageRepository = MockRecipeImageRepository()
    ) -> RecipeDraftViewModel {
        RecipeDraftViewModel(dishRepository: repo, imageRepository: imageRepo)
    }

    private func makeImage(size: CGSize = CGSize(width: 10, height: 10)) -> UIImage {
        UIGraphicsImageRenderer(size: size).image { _ in }
    }

    private func rafIngredients() -> [Ingredient] {
        [
            Ingredient.makeMock(
                id: "ing-espresso", name: "Espresso",
                per100g: CachedMacros(kcal: 5, p: 0.1, f: 0, c: 0.8), emoji: "☕️"
            ),
            Ingredient.makeMock(
                id: "ing-cream", name: "Cream 20%", brand: "MockDairy",
                per100g: CachedMacros(kcal: 207, p: 2.8, f: 20, c: 3.7)
            ),
            Ingredient.makeMock(
                id: "ing-sugar", name: "Vanilla Sugar",
                per100g: CachedMacros(kcal: 400, p: 0, f: 0, c: 99.8)
            )
        ]
    }

    private func makeRafDraft(
        repo: MockDishRepository = MockDishRepository(),
        imageRepo: MockRecipeImageRepository = MockRecipeImageRepository()
    ) -> RecipeDraftViewModel {
        let vm = makeVM(repo: repo, imageRepo: imageRepo)
        vm.name = "Раф"
        vm.isLiquid = true
        vm.appendIngredients(rafIngredients())
        vm.setGrams(rowId: vm.rows[0].rowId, text: "40")
        vm.setGrams(rowId: vm.rows[1].rowId, text: "100")
        vm.setGrams(rowId: vm.rows[2].rowId, text: "15")
        return vm
    }

    private func makeSheetPanDraft(repo: MockDishRepository = MockDishRepository()) -> RecipeDraftViewModel {
        let vm = makeVM(repo: repo)
        vm.name = "Sheet-Pan Garlic Chicken"
        vm.appendIngredients([
            Ingredient.makeMock(id: "ing-chicken", name: "Chicken Thigh Raw",
                                per100g: CachedMacros(kcal: 209, p: 17.2, f: 15.2, c: 0)),
            Ingredient.makeMock(id: "ing-onion", name: "Yellow Onion",
                                per100g: CachedMacros(kcal: 40, p: 1.1, f: 0.1, c: 9.3)),
            Ingredient.makeMock(id: "ing-sweet-potato", name: "Sweet Potato Raw",
                                per100g: CachedMacros(kcal: 86, p: 1.6, f: 0.1, c: 20.1)),
            Ingredient.makeMock(id: "ing-olive-oil", name: "Olive Oil",
                                per100g: CachedMacros(kcal: 884, p: 0, f: 100, c: 0))
        ])
        vm.setGrams(rowId: vm.rows[0].rowId, text: "800")
        vm.setGrams(rowId: vm.rows[1].rowId, text: "350")
        vm.setGrams(rowId: vm.rows[2].rowId, text: "220")
        vm.setGrams(rowId: vm.rows[3].rowId, text: "30")
        return vm
    }

    func test_canProceedFromName_emptyOrWhitespaceName_isFalse_perPrototypeStep1Gate() {
        let vm = makeVM()
        XCTAssertFalse(vm.canProceedFromName,
                       "PROTOTYPE_SPEC.md Step 1: 'Next needs a non-empty name' — fresh draft starts gated.")
        vm.name = "   "
        XCTAssertFalse(vm.canProceedFromName,
                       "PROTOTYPE_SPEC.md Step 1: whitespace-only name is not a name.")
        vm.name = "Раф"
        XCTAssertTrue(vm.canProceedFromName,
                      "PROTOTYPE_SPEC.md Step 1: a non-empty name unlocks Next.")
    }

    func test_canProceedFromIngredients_zeroRows_isFalse_perSpec5_4() {
        let vm = makeVM()
        XCTAssertFalse(vm.canProceedFromIngredients,
                       "recipes.md §5.4: 'A recipe cannot be saved with zero ingredients'.")
    }

    func test_canProceedFromIngredients_emptyGramsRow_isFalse_perSpec1_2NoPrefill() {
        let vm = makeVM()
        vm.appendIngredients([Ingredient.makeMock(id: "ing-1", name: "Espresso")])
        XCTAssertFalse(vm.canProceedFromIngredients,
                       "recipes.md §1.2: rows land with EMPTY grams fields (no 100 g prefill) and 'Save stays " +
                           "disabled until every row has grams ≥ 1'.")
    }

    func test_canProceedFromIngredients_zeroGrams_isFalse_perSpec4Bounds() {
        let vm = makeVM()
        vm.appendIngredients([Ingredient.makeMock(id: "ing-1", name: "Espresso")])
        vm.setGrams(rowId: vm.rows[0].rowId, text: "0")
        XCTAssertFalse(vm.canProceedFromIngredients,
                       "recipes.md §4: ingredient grams 1…5000 — 0 is below the floor, the gate stays closed.")
    }

    func test_canProceedFromIngredients_5001Grams_isFalse_perSpec4Bounds() {
        let vm = makeVM()
        vm.appendIngredients([Ingredient.makeMock(id: "ing-1", name: "Espresso")])
        vm.setGrams(rowId: vm.rows[0].rowId, text: "5001")
        XCTAssertFalse(vm.canProceedFromIngredients,
                       "recipes.md §4: ingredient grams 1…5000 — 5001 is above the ceiling.")
        XCTAssertTrue(vm.rows[0].isInvalid,
                      "PROTOTYPE_SPEC.md Step 2: grams outside 1–5000 renders the invalid (red ring) chip state.")
    }

    func test_canProceedFromIngredients_boundaryGrams1And5000_isTrue_perSpec4Bounds() {
        let vm = makeVM()
        vm.appendIngredients([
            Ingredient.makeMock(id: "ing-1", name: "A"),
            Ingredient.makeMock(id: "ing-2", name: "B")
        ])
        vm.setGrams(rowId: vm.rows[0].rowId, text: "1")
        vm.setGrams(rowId: vm.rows[1].rowId, text: "5000")
        XCTAssertTrue(vm.canProceedFromIngredients,
                      "recipes.md §4: 1 and 5000 are both inclusive bounds of the grams range.")
    }

    func test_canProceedFromIngredients_41Rows_isFalse_perSpec4IngredientCap() {
        let vm = makeVM()
        let fortyOne = (0..<41).map { Ingredient.makeMock(id: "ing-\($0)", name: "Ingredient \($0)") }
        vm.appendIngredients(fortyOne)
        for row in vm.rows {
            vm.setGrams(rowId: row.rowId, text: "10")
        }
        XCTAssertFalse(vm.canProceedFromIngredients,
                       "recipes.md §4: ingredients 1…40 — a 41st row blocks the gate.")
    }

    func test_kcalForGrams_chickenThigh800gAt209_returns1672_matchesRecipeMathKcal_perSheetPanFixture() throws {
        let vm = makeVM()
        vm.appendIngredients([
            Ingredient.makeMock(id: "ing-chicken", name: "Chicken Thigh Raw",
                                per100g: CachedMacros(kcal: 209, p: 17.2, f: 15.2, c: 0))
        ])
        vm.setGrams(rowId: vm.rows[0].rowId, text: "800")
        let kcalForGrams = try XCTUnwrap(
            vm.rows[0].kcalForGrams,
            "A row with grams typed and gate-passing per100g must report a non-nil kcalForGrams."
        )
        XCTAssertEqual(
            kcalForGrams, 1672, accuracy: 0.001,
            "recipes.md §4 Sheet-Pan fixture: 800 / 100 × 209 = 1672, hand-computed before running. " +
                "Row.kcalForGrams delegates to RecipeMath.kcal(grams:per100g:) — this regression guard catches " +
                "the extraction drifting from the shared Domain formula (e.g. reverting to a stale inline " +
                "grams/1000×per100g.kcal or dropping the grams parse)."
        )
        XCTAssertEqual(
            kcalForGrams, RecipeMath.kcal(grams: 800, per100g: vm.rows[0].per100g), accuracy: 0.001,
            "Row.kcalForGrams and RecipeMath.kcal(grams:per100g:) must agree for the same inputs — the extraction " +
                "must not have introduced any divergent scaling."
        )
    }

    func test_kcalForGrams_emptyGramsText_returnsNil_neverFabricatesZero_perHonestNumbersRule() {
        let vm = makeVM()
        vm.appendIngredients([Ingredient.makeMock(id: "ing-1", name: "Espresso",
                                                  per100g: CachedMacros(kcal: 5, p: 0.1, f: 0, c: 0.8))])
        XCTAssertNil(
            vm.rows[0].kcalForGrams,
            "CLAUDE.md standing rule 4 (honest numbers): a row with no grams typed yet must report kcalForGrams " +
                "nil, never a fabricated 0. Catches: 'guard let gramsValue else { return nil }' being replaced " +
                "with a '?? 0' default that would render a false '0 kcal' preview."
        )
    }

    func test_appendIngredients_imageURL_threadsFromHistoryIngredientIntoRow_perImageWiringSpec() {
        let vm = makeVM()
        vm.appendIngredients([
            Ingredient.makeMock(id: "ing-image", name: "Espresso",
                                imageURL: "https://caloriest-api.comeodore.services/v1/image/espresso")
        ])
        XCTAssertEqual(
            vm.rows[0].imageURL,
            "https://caloriest-api.comeodore.services/v1/image/espresso",
            "Task spec (image wiring): RecipeDraftViewModel.Row(history:) must carry imageURL from the picked " +
                "Ingredient, mirroring emoji. Catches: the field being dropped when building a draft row."
        )
    }

    func test_buildDish_imageURL_threadsFromRowIntoDishIngredientSnapshot_perImageWiringSpec() {
        let vm = makeVM()
        vm.appendIngredients([
            Ingredient.makeMock(id: "ing-image", name: "Espresso",
                                imageURL: "https://caloriest-api.comeodore.services/v1/image/espresso")
        ])
        vm.setGrams(rowId: vm.rows[0].rowId, text: "40")

        let dish = vm.buildDish()

        XCTAssertEqual(
            dish.ingredients[0].imageURL,
            "https://caloriest-api.comeodore.services/v1/image/espresso",
            "Task spec (image wiring): RecipeDraftViewModel.buildDish must carry row.imageURL into the frozen " +
                "DishIngredient snapshot, mirroring emoji end-to-end (CLAUDE.md §6 'frozen at save'). " +
                "Catches: buildDish dropping imageURL while still carrying emoji."
        )
    }

    func test_appendIngredients_source_threadsFromHistoryIngredientIntoRow_expectedFromSpec() {
        let vm = makeVM()
        vm.appendIngredients([
            Ingredient.makeMock(id: "ing-source", name: "Espresso", source: .silpo)
        ])
        XCTAssertEqual(
            vm.rows[0].source,
            .silpo,
            "docs/decisions/food-data-source.md rev 2.3: RecipeDraftViewModel.Row(history:) must carry source " +
                "from the picked Ingredient, mirroring emoji/imageURL. Catches: the field being dropped when " +
                "building a draft row from history."
        )
    }

    func test_buildDish_source_threadsFromRowIntoDishIngredientSnapshot_expectedFromSpec() {
        let vm = makeVM()
        vm.appendIngredients([
            Ingredient.makeMock(id: "ing-source", name: "Espresso", source: .off)
        ])
        vm.setGrams(rowId: vm.rows[0].rowId, text: "40")

        let dish = vm.buildDish()

        XCTAssertEqual(
            dish.ingredients[0].source,
            .off,
            "docs/decisions/food-data-source.md rev 2.3: RecipeDraftViewModel.buildDish must carry row.source into " +
                "the frozen DishIngredient snapshot, mirroring emoji/imageURL end-to-end. " +
                "Catches: buildDish dropping source while still carrying emoji."
        )
    }

    func test_editMode_loadsExistingDish_source_threadsFromSnapshotIntoRow_expectedFromSpec() {
        let dish = Dish.makeMock(
            name: "Raf Coffee",
            ingredients: [
                DishIngredient.makeMock(name: "Espresso", grams: 40, source: .gemini)
            ],
            rawWeightG: 40
        )
        let vm = RecipeDraftViewModel(dish: dish, dishRepository: MockDishRepository())
        XCTAssertEqual(
            vm.rows[0].source,
            .gemini,
            "docs/decisions/food-data-source.md rev 2.3: RecipeDraftViewModel.Row(snapshot:) must carry source " +
                "from the loaded DishIngredient snapshot when editing an existing recipe, mirroring emoji. " +
                "Catches: the edit-mode loader dropping source while emoji survives."
        )
    }

    func test_editMode_loadsExistingDish_nilSource_threadsAsNilIntoRow_perLegacyDishSpec() {
        let dish = Dish.makeMock(
            name: "Legacy Soup",
            ingredients: [
                DishIngredient.makeMock(name: "Legacy Onion", grams: 50, source: nil)
            ],
            rawWeightG: 50
        )
        let vm = RecipeDraftViewModel(dish: dish, dishRepository: MockDishRepository())
        XCTAssertNil(
            vm.rows[0].source,
            "docs/decisions/food-data-source.md rev 2.3: 'legacy dish docs without the key decode to nil' — " +
                "RecipeDraftViewModel.Row(snapshot:) must carry a nil source through as nil, never fabricate a " +
                "default case for a legacy ingredient snapshot."
        )
    }

    func test_editMode_loadsExistingDish_imageURL_threadsFromSnapshotIntoRow_perImageWiringSpec() {
        let dish = Dish.makeMock(
            name: "Raf Coffee",
            ingredients: [
                DishIngredient.makeMock(
                    name: "Espresso", grams: 40,
                    imageURL: "https://caloriest-api.comeodore.services/v1/image/espresso"
                )
            ],
            rawWeightG: 40
        )
        let vm = RecipeDraftViewModel(dish: dish, dishRepository: MockDishRepository())
        XCTAssertEqual(
            vm.rows[0].imageURL,
            "https://caloriest-api.comeodore.services/v1/image/espresso",
            "Task spec (image wiring): RecipeDraftViewModel.Row(snapshot:) must carry imageURL from the loaded " +
                "DishIngredient snapshot when editing an existing recipe, mirroring emoji. " +
                "Catches: the edit-mode loader dropping imageURL while emoji survives."
        )
    }

    func test_isFixed_derivedFromCookedWeight_noStoredModeFlag_perSpec1_1() {
        let vm = makeSheetPanDraft()
        XCTAssertTrue(vm.isFixed,
                      "recipes.md §1.1: no cooked weight entered ≡ FIXED.")
        vm.setCookedText("1100")
        XCTAssertFalse(vm.isFixed,
                       "recipes.md §1.1: entering a plausible cooked weight flips the derived mode to RESCALED.")
        vm.setCookedText("")
        XCTAssertTrue(vm.isFixed,
                      "PROTOTYPE_SPEC.md Step 3: 'Clearing the field returns to fixed'.")
        XCTAssertNil(vm.cookedWeightG,
                     "recipes.md §3: cleared cooked weight persists as nil, not 0.")
    }

    func test_setCookedText_plausibleValue_liveCommits_perPrototypeStep3() {
        let vm = makeSheetPanDraft()
        vm.setCookedText("1100")
        XCTAssertEqual(vm.cookedWeightG, 1100,
                       "PROTOTYPE_SPEC.md Step 3: a typed value inside bounds AND inside 25–300% of raw (350…4200 " +
                           "for raw 1400) commits live so the preview rescales immediately.")
        XCTAssertNil(vm.cookedProblem,
                     "PROTOTYPE_SPEC.md Step 3: a plausible draft shows no warning.")
        XCTAssertEqual(vm.per100g.kcal, 206.0363636, accuracy: 0.001,
                       "recipes.md §4 Sheet-Pan fixture: per100g.kcal = 2266.4 × 100 / 1100 = 206.036….")
    }

    func test_setCookedText_doubtfulValue_isNotUsedWhileTyping_andNeverReplaced() {
        let vm = makeSheetPanDraft()
        vm.setCookedText("1100")
        vm.setCookedText("9")
        XCTAssertNil(vm.cookedWeightG, "9 g is below 25% of raw 1400: the preview must not use it, nor the old 1100.")
        XCTAssertEqual(vm.cookedWeightText, "9")
        XCTAssertEqual(vm.cookedProblem, .doubtful)
        XCTAssertFalse(vm.showsCookedProblem(whileTyping: true), "9 can still become 900.")
        XCTAssertTrue(vm.showsCookedProblem(whileTyping: false))
    }

    func test_finishCookedWeight_doubtfulDraft_keepsTheNumberAndPulsesOnce() {
        let vm = makeSheetPanDraft()
        vm.setCookedText("9")
        let pulseBefore = vm.cookedProblemPulse
        vm.finishCookedWeight()
        vm.finishCookedWeight()
        XCTAssertEqual(vm.cookedWeightText, "9")
        XCTAssertEqual(vm.cookedWeightG, 9)
        XCTAssertTrue(vm.needsCookedConfirmation)
        XCTAssertEqual(vm.cookedProblemPulse, pulseBefore + 1)
    }

    func test_finishCookedWeight_emptyText_commitsNil_fixedMode_perPrototypeStep3() {
        let vm = makeSheetPanDraft()
        vm.setCookedText("1100")
        vm.setCookedText("")
        vm.finishCookedWeight()
        XCTAssertNil(vm.cookedWeightG,
                     "PROTOTYPE_SPEC.md Step 3: clearing the field and blurring returns the recipe to FIXED (nil).")
        XCTAssertEqual(vm.cookedWeightText, "",
                       "PROTOTYPE_SPEC.md Step 3: the field stays empty after the nil commit.")
    }

    func test_setCookedText_sanitizesToDigits_andKeepsOneDigitMoreThanTheLimit() {
        let vm = makeSheetPanDraft()
        vm.setCookedText("1a1.0b0")
        XCTAssertEqual(vm.cookedWeightText, "11.0",
                       "Plan §A (Phase 2): the cooked field is now precision=1 — letters stripped, " +
                           "dot is the separator; digits before + one decimal digit preserved: '1a1.0b0' → '11.0'. " +
                           "Mutant: precision=0 would strip the decimal part and return '11'.")
        vm.setCookedText("123456")
        XCTAssertEqual(vm.cookedWeightText, "123456",
                       "A sixth digit must stay visible, so that the screen can say the number is too large.")
    }

    func test_setGrams_sanitizesToDigits_andNeverCutsThem() {
        let vm = makeVM()
        vm.appendIngredients([Ingredient.makeMock(id: "ing-1", name: "Espresso")])
        let rowId = vm.rows[0].rowId
        vm.setGrams(rowId: rowId, text: "4g0!")
        XCTAssertEqual(vm.rows[0].gramsText, "40",
                       "PROTOTYPE_SPEC.md Step 2: the grams chip is a numberPad field — non-digits never land.")
        vm.setGrams(rowId: rowId, text: "123456")
        XCTAssertEqual(vm.rows[0].gramsText, "123456")
        XCTAssertTrue(vm.rows[0].isInvalid)
    }

    func test_sanitizedGrams_exactlyFourDigits_returnsUnchanged_expectedFromSpec() {
        XCTAssertEqual(
            RecipeDraftViewModel.sanitizedGrams("1234"),
            "1234",
            "CLAUDE.md §7.7 a 4-digit string must pass unchanged. " +
                "Mutant: prefix(3) would drop the 4th digit and return '123'."
        )
    }

    func test_sanitizedGrams_neverCutsDigits() {
        XCTAssertEqual(RecipeDraftViewModel.sanitizedGrams("15000"), "15000", "15000 must not turn into 1500")
        XCTAssertEqual(RecipeDraftViewModel.sanitizedGrams("123456"), "123456")
    }

    func test_sanitizedGrams_nonDigitsStripped_expectedFromSpec() {
        XCTAssertEqual(
            RecipeDraftViewModel.sanitizedGrams("12a3"),
            "123",
            "CLAUDE.md §7.7: sanitizer strips non-digit characters (letters, punctuation). " +
                "Mutant: digit filter omitted — 'a' survives and Double('12a3') returns nil, breaking gramsValue."
        )
    }

    func test_sanitizedGrams_zero_returnsZero_expectedFromSpec() {
        XCTAssertEqual(
            RecipeDraftViewModel.sanitizedGrams("0"),
            "0",
            "CLAUDE.md §7.7: '0' is a single digit and must pass through (the grams-range gate rejects it later). " +
                "Mutant: a min-value guard would turn '0' into '' and prevent the user from seeing the invalid state."
        )
    }

    func test_sanitizedGrams_empty_returnsEmpty_expectedFromSpec() {
        XCTAssertEqual(
            RecipeDraftViewModel.sanitizedGrams(""),
            "",
            "CLAUDE.md §7.7: empty input must produce empty output (the row stays in unfilled state). " +
                "Mutant: crash or nil on empty string."
        )
    }

    func test_sanitizedGrams_zerosInFrontAreDropped() {
        XCTAssertEqual(RecipeDraftViewModel.sanitizedGrams("0050"), "50")
    }

    func test_sanitizedCooked_fiveDigits_returnsUnchanged_expectedFromSpec() {
        XCTAssertEqual(
            RecipeDraftViewModel.sanitizedCooked("12345"),
            "12345",
            "CLAUDE.md §7.7 a 5-digit string must pass unchanged. " +
                "Mutant: prefix(4) would drop the 5th digit and return '1234'."
        )
    }

    func test_sanitizedCooked_neverCutsDigits() {
        XCTAssertEqual(RecipeDraftViewModel.sanitizedCooked("1234567"), "1234567")
    }

    func test_sanitizedCooked_nonDigitsStripped_expectedFromSpec() {
        XCTAssertEqual(
            RecipeDraftViewModel.sanitizedCooked("1a2.3b"),
            "12.3",
            "Plan §A (Phase 2): cooked field is now precision=1. " +
                "Letters stripped; dot is the separator; integer part '12' + decimal part '3' → '12.3'. " +
                "Mutant: precision=0 would return '12' (discarding '.3'); precision=2 would try to keep more decimals."
        )
    }

    func test_sanitizedCooked_empty_returnsEmpty_expectedFromSpec() {
        XCTAssertEqual(
            RecipeDraftViewModel.sanitizedCooked(""),
            "",
            "CLAUDE.md §7.7: empty input returns empty output (field in the nil/fixed placeholder state). " +
                "Mutant: crash or returns '0' as a default."
        )
    }

    func test_sanitizedGrams_inputWithDot_preservesOneDecimal_expectedFromSpec() {
        XCTAssertEqual(
            RecipeDraftViewModel.sanitizedGrams("12.5"),
            "12.5",
            "Plan §A (Phase 2): sanitizedGrams delegates to NumericSanitizer.sanitize(precision: 1). " +
                "precision=1 preserves exactly one decimal place — '12.5' passes through unchanged. " +
                "Mutant: delegation using precision=0 would strip the dot and return '12'."
        )
    }

    func test_sanitizedCooked_inputWithDot_preservesOneDecimal_expectedFromSpec() {
        XCTAssertEqual(
            RecipeDraftViewModel.sanitizedCooked("100.9"),
            "100.9",
            "Plan §A (Phase 2): sanitizedCooked delegates to NumericSanitizer.sanitize(precision: 1). " +
                "precision=1 preserves exactly one decimal place — '100.9' passes through unchanged. " +
                "Mutant: delegation using precision=0 would strip the dot and return '100'."
        )
    }

    func test_isDirty_freshCreateDraft_isClean_perPrototypeStep1Cancel() {
        let vm = makeVM()
        XCTAssertFalse(vm.isDirty,
                       "PROTOTYPE_SPEC.md Step 1: 'Cancel with a dirty draft → Discard recipe? alert' — a fresh, " +
                           "untouched draft must NOT trigger the alert.")
    }

    func test_isDirty_nameEdit_flipsDirty() {
        let vm = makeVM()
        vm.name = "Р"
        XCTAssertTrue(vm.isDirty,
                      "PROTOTYPE_SPEC.md Step 1: any typed name makes the draft dirty so Cancel confirms discard.")
    }

    func test_isDirty_editMode_baselineIsLoadedDish_cleanUntilChanged() {
        let dish = Dish.makeMock(
            name: "Раф",
            ingredients: [DishIngredient.makeMock(name: "Espresso", grams: 40,
                                                  per100g: CachedMacros(kcal: 5, p: 0.1, f: 0, c: 0.8))],
            rawWeightG: 40,
            cookedWeightG: nil,
            isLiquid: true
        )
        let vm = RecipeDraftViewModel(dish: dish, dishRepository: MockDishRepository())
        XCTAssertFalse(vm.isDirty,
                       "PROTOTYPE_SPEC.md: 'create = edit, prefilled' — opening an existing recipe untouched is clean.")
        let rowId = vm.rows[0].rowId
        vm.setGrams(rowId: rowId, text: "45")
        XCTAssertTrue(vm.isDirty,
                      "Editing a row's grams diverges from the loaded baseline → dirty.")
        vm.setGrams(rowId: rowId, text: "40")
        XCTAssertFalse(vm.isDirty,
                       "Restoring the original grams returns the signature to the baseline → clean again.")
    }

    func test_deleteRow_removesRowAndExposesPendingDeletion_perPrototypeStep2() {
        let vm = makeRafDraft()
        let middle = vm.rows[1]
        vm.deleteRow(rowId: middle.rowId)
        XCTAssertEqual(vm.rows.map(\.name), ["Espresso", "Vanilla Sugar"],
                       "PROTOTYPE_SPEC.md Step 2: swipe-delete removes exactly the targeted row.")
        XCTAssertEqual(vm.pendingRowDeletion?.row.name, "Cream 20%",
                       "PROTOTYPE_SPEC.md Step 2: the undo toast carries the removed row.")
        XCTAssertEqual(vm.pendingRowDeletion?.index, 1,
                       "The pending deletion remembers the original index for positional restore.")
    }

    func test_undoRowDeletion_restoresRowAtOriginalPosition_perPrototypeStep2() {
        let vm = makeRafDraft()
        let middle = vm.rows[1]
        vm.deleteRow(rowId: middle.rowId)
        vm.undoRowDeletion()
        XCTAssertEqual(vm.rows.map(\.name), ["Espresso", "Cream 20%", "Vanilla Sugar"],
                       "PROTOTYPE_SPEC.md Step 2: undo restores the row at its original position, not appended at the end.")
        XCTAssertEqual(vm.rows[1].gramsText, "100",
                       "Undo restores the full row snapshot including its typed grams.")
        XCTAssertNil(vm.pendingRowDeletion,
                     "Undo consumes the pending deletion so the toast dismisses.")
    }

    func test_rowMatching_findsDraftRowByIdentity_perSpec5_3DuplicateUnwind() {
        let vm = makeRafDraft()
        let duplicate = IngredientIdentity(barcode: nil, name: "  CREAM   20% ", brand: "mockdairy")
        let match = vm.row(matching: duplicate)
        XCTAssertEqual(match?.name, "Cream 20%",
                       "recipes.md §5.3: 'a level-2 hit matching an existing draft row (barcode, else normalised " +
                           "name+brand) highlights the existing row instead of adding a second one'.")
        let stranger = IngredientIdentity(barcode: nil, name: "Oat Milk", brand: nil)
        XCTAssertNil(vm.row(matching: stranger),
                     "A non-matching identity must not collide with any draft row.")
    }

    func test_highlightRow_setsThenAutoClears_perPrototypeDuplicatePulse() async {
        let vm = makeRafDraft()
        let target = vm.rows[0].rowId
        vm.highlightRow(target)
        XCTAssertEqual(vm.highlightedRowId, target,
                       "PROTOTYPE_SPEC.md: duplicate hit → '1.4 s green highlight pulse on the existing row'.")
        await pollUntil(timeout: 2.5) { vm.highlightedRowId == nil }
        XCTAssertNil(vm.highlightedRowId,
                     "PROTOTYPE_SPEC.md motion table: the duplicate-hit highlight clears itself after ~1.4 s.")
    }

    func test_save_blockedWhenGatesFail_doesNotTouchRepository_perSpec5_2() async {
        let repo = MockDishRepository()
        let vm = makeVM(repo: repo)
        vm.appendIngredients([Ingredient.makeMock(id: "ing-1", name: "Espresso")])
        vm.setGrams(rowId: vm.rows[0].rowId, text: "40")
        let saved = await vm.save(uid: "uid-recipes", history: [])
        XCTAssertFalse(saved,
                       "recipes.md §5.2: Save is 'enabled when name non-empty AND ≥1 ingredient AND all grams ≥ 1' — " +
                           "an empty name blocks the commit.")
        XCTAssertEqual(repo.saveDishCallCount, 0,
                       "A blocked save must never reach the WriteBatch primitive.")
    }

    func test_save_rafDraft_buildsDishWithSpec4DerivedValues_andReturnsTrue() async {
        let repo = MockDishRepository()
        repo.saveDishHandler = { _, _, _ in "dish-raf" }
        let vm = makeRafDraft(repo: repo)

        let saved = await vm.save(uid: "uid-recipes", history: [])

        XCTAssertTrue(saved,
                      "recipes.md §5.2: a valid draft commits and the builder closes.")
        XCTAssertFalse(vm.saving,
                       "The save machine resets `saving` after the repository returns.")
        XCTAssertNil(vm.saveError,
                     "A successful commit leaves no saveError.")
        XCTAssertEqual(repo.saveDishCallCount, 1,
                       "recipes.md §5.2: 'Save = one WriteBatch' — exactly one repository call per tap.")
        XCTAssertEqual(repo.saveDishLastUid, "uid-recipes",
                       "The commit targets the signed-in uid's namespace.")
        let dish = repo.saveDishLastDish
        XCTAssertEqual(dish?.name, "Раф",
                       "recipes.md §3: dish name comes from the trimmed draft name.")
        XCTAssertEqual(dish?.isLiquid, true,
                       "recipes.md §1.2: the name-screen Liquid switcher lands as dish-level isLiquid.")
        XCTAssertNil(dish?.cookedWeightG,
                     "recipes.md §1.1: no cooked weight typed → FIXED recipe persists nil.")
        XCTAssertEqual(dish?.rawWeightG ?? -1, 155, accuracy: 0.001,
                       "recipes.md §4 Раф fixture: rawWeightG = 40 + 100 + 15 = 155.")
        XCTAssertEqual(dish?.totals.kcal ?? -1, 269, accuracy: 0.001,
                       "recipes.md §4 Раф fixture: totals.kcal = 2 + 207 + 60 = 269, hand-computed from the spec.")
        XCTAssertEqual(dish?.per100g.kcal ?? -1, 173.5483871, accuracy: 0.001,
                       "recipes.md §4 Раф fixture: per100g.kcal = 269 × 100 / 155.")
        XCTAssertEqual(dish?.ingredients.first?.emoji, "☕️",
                       "The fixture of AC-1: the first ingredient of the new recipe has an emoji.")
        XCTAssertNil(dish?.emoji,
                     "AC-1: a new recipe whose first ingredient has an emoji is saved without an emoji; " +
                         "the server chooses it.")
        XCTAssertEqual(dish?.ingredients.map(\.name), ["Espresso", "Cream 20%", "Vanilla Sugar"],
                       "recipes.md §3: embedded snapshots preserve the draft row order.")
        XCTAssertEqual(dish?.ingredients.map(\.grams) ?? [], [40, 100, 15],
                       "recipes.md §4 Раф fixture: snapshot grams are the typed inline values.")
        XCTAssertEqual(dish?.ingredients[0].per100g.kcal ?? -1, 5, accuracy: 0.001,
                       "recipes.md §3: 'per100g — snapshot at add time' frozen onto the dish doc.")
    }

    func test_save_repositoryThrows_setsSaveErrorAndReturnsFalse_savingResets() async {
        let repo = MockDishRepository()
        repo.saveDishHandler = { _, _, _ in
            throw NSError(domain: "firestore", code: 14,
                          userInfo: [NSLocalizedDescriptionKey: "offline"])
        }
        let vm = makeRafDraft(repo: repo)

        let saved = await vm.save(uid: "uid-recipes", history: [])

        XCTAssertFalse(saved,
                       "A failed WriteBatch must not report success — the builder stays open.")
        XCTAssertEqual(vm.saveError, .commitFailed("offline"),
                       "The save machine surfaces the underlying error message for the review-step caption.")
        XCTAssertFalse(vm.saving,
                       "`saving` resets on failure so the Save CTA re-enables for a retry.")
    }

    func test_save_editMode_preservesDishIdentity_perSpec5_2EditSemantics() async {
        let repo = MockDishRepository()
        let original = Dish.makeMock(
            id: "dish-existing",
            name: "Раф",
            emoji: "☕️",
            ingredients: [DishIngredient.makeMock(name: "Espresso", grams: 40,
                                                  per100g: CachedMacros(kcal: 5, p: 0.1, f: 0, c: 0.8))],
            rawWeightG: 40,
            isLiquid: true
        )
        let vm = RecipeDraftViewModel(dish: original, dishRepository: repo)
        vm.setGrams(rowId: vm.rows[0].rowId, text: "50")

        let saved = await vm.save(uid: "uid-recipes", history: [])

        XCTAssertTrue(saved, "A valid edit commits.")
        XCTAssertEqual(repo.saveDishLastDish?.id, "dish-existing",
                       "recipes.md §5.2 edit semantics: Save updates the SAME dish doc — a new id would orphan the " +
                           "original and duplicate the recipe in the list.")
        XCTAssertEqual(repo.saveDishLastDish?.totals.kcal ?? -1, 2.5, accuracy: 0.001,
                       "recipes.md §5.2: 'Save recomputes totals/per100g' — 50 g @ 5 kcal/100 g = 2.5 kcal.")
        XCTAssertEqual(repo.saveDishLastDish?.emoji, "☕️",
                       "AC-2: an edited recipe is saved with the emoji it had.")
    }

    func test_save_editMode_keepsTheRecipesOwnEmoji_notTheFirstIngredients() async {
        let repo = MockDishRepository()
        let original = Dish.makeMock(
            id: "dish-existing",
            name: "Раф",
            emoji: "☕️",
            ingredients: [DishIngredient.makeMock(name: "Cream 20%", grams: 100, emoji: "🥛")],
            rawWeightG: 100
        )
        let vm = RecipeDraftViewModel(dish: original, dishRepository: repo)
        vm.name = "Raf with vanilla"
        vm.setGrams(rowId: vm.rows[0].rowId, text: "120")

        let saved = await vm.save(uid: "uid-recipes", history: [])

        XCTAssertTrue(saved, "A valid edit commits.")
        XCTAssertEqual(repo.saveDishLastDish?.ingredients.first?.emoji, "🥛",
                       "The fixture of AC-2: the first ingredient has another emoji than the recipe.")
        XCTAssertEqual(repo.saveDishLastDish?.emoji, "☕️",
                       "AC-2: an edited recipe is saved with the emoji it had, also after a new name and " +
                           "new grams, never with the emoji of its first ingredient.")
    }

    func test_save_editMode_ofARecipeWithoutEmoji_savesItWithoutOne() async {
        let repo = MockDishRepository()
        let original = Dish.makeMock(
            id: "dish-existing",
            name: "Раф",
            emoji: nil,
            ingredients: [DishIngredient.makeMock(name: "Cream 20%", grams: 100, emoji: "🥛")],
            rawWeightG: 100
        )
        let vm = RecipeDraftViewModel(dish: original, dishRepository: repo)
        vm.setGrams(rowId: vm.rows[0].rowId, text: "120")

        let saved = await vm.save(uid: "uid-recipes", history: [])

        XCTAssertTrue(saved, "A valid edit commits.")
        XCTAssertNil(repo.saveDishLastDish?.emoji,
                     "AC-2: an edited recipe is saved with the emoji it had; one that waits for the server's " +
                         "pick had none and takes none from its first ingredient (AC-1).")
    }

    // MARK: - descriptionText

    func test_setDescriptionText_capsAt2000Characters_expectedFromSpec() {
        let vm = makeVM()
        let tooLong = String(repeating: "x", count: 2500)

        vm.setDescriptionText(tooLong)

        XCTAssertEqual(
            vm.descriptionText.count, 2000,
            "Task spec: 'capped at 2000' — RecipeDraftViewModel.descriptionMaxLength mirrors " +
                "RecipeMath.descriptionLengthRange.upperBound. Typed input beyond the cap must be truncated live, " +
                "mirroring setGrams/setCookedText's sanitize-on-keystroke behaviour. " +
                "Mutant: no cap applied, letting an unbounded string reach buildDish()."
        )
        XCTAssertEqual(
            vm.descriptionText, String(repeating: "x", count: 2000),
            "The cap must keep the FIRST 2000 characters (a prefix), not the last 2000 or a truncated-then-reordered value."
        )
    }

    func test_setDescriptionText_within2000_setsExactly_expectedFromSpec() {
        let vm = makeVM()

        vm.setDescriptionText("A cozy espresso with steamed cream.")

        XCTAssertEqual(vm.descriptionText, "A cozy espresso with steamed cream.",
                       "Text within the cap must be stored verbatim, unmodified.")
    }

    func test_buildDish_descriptionText_trimmedNonEmpty_savesTrimmedValue_expectedFromSpec() {
        let vm = makeVM()
        vm.setDescriptionText("  A lovely soup.  ")

        let dish = vm.buildDish()

        XCTAssertEqual(
            dish.descriptionText, "A lovely soup.",
            "Task spec: buildDish threads descriptionText through trimmedNonEmpty before persisting — " +
                "surrounding whitespace must be trimmed. Mutant: the raw untrimmed draft string is persisted."
        )
    }

    func test_buildDish_descriptionText_whitespaceOnly_savesNil_expectedFromSpec() {
        let vm = makeVM()
        vm.setDescriptionText("      ")

        let dish = vm.buildDish()

        XCTAssertNil(
            dish.descriptionText,
            "Task spec: 'trimmed-empty saves as nil in buildDish' — a whitespace-only draft description must " +
                "persist as nil, not an empty or whitespace-only string. Mutant: buildDish persists '' instead of nil."
        )
    }

    func test_buildDish_descriptionText_untouchedDraft_savesNil_expectedFromSpec() {
        let vm = makeVM()

        let dish = vm.buildDish()

        XCTAssertNil(dish.descriptionText, "A fresh, untouched draft (empty description) must persist nil.")
    }

    func test_isDirty_descriptionEdit_flipsDirty_thenCleanOnRevert_expectedFromSpec() {
        let vm = makeVM()
        XCTAssertFalse(vm.isDirty, "A fresh draft with no description edits starts clean.")

        vm.setDescriptionText("A note about this recipe.")
        XCTAssertTrue(
            vm.isDirty,
            "Task spec: 'isDirty tracks description ... changes' — typing a description must flip the draft dirty, " +
                "mirroring how a typed name flips it dirty."
        )

        vm.setDescriptionText("")
        XCTAssertFalse(vm.isDirty, "Restoring the original empty description returns the signature to baseline.")
    }

    // MARK: - Photo state machine

    func test_setPhoto_transitionsSynchronouslyToUploading_expectedFromSpec() {
        let vm = makeVM()

        vm.setPhoto(makeImage())

        XCTAssertTrue(
            vm.photo.isUploading,
            "setPhoto must transition to .uploading synchronously, before the async encode/upload resolves, so " +
                "the picker sheet can dismiss showing a spinner immediately."
        )
        XCTAssertTrue(vm.photo.hasPhoto, "An .uploading state counts as 'has photo' for gating removePhoto/isDirty.")
    }

    func test_setPhoto_success_resolvesToUploadedWithServerURL_expectedFromSpec() async {
        let imageRepo = MockRecipeImageRepository()
        let entryGate = AsyncGate()
        let releaseGate = AsyncGate()
        imageRepo.uploadHandler = { _ in
            await entryGate.open()
            await releaseGate.wait()
            return UploadedRecipeImage(
                id: "up-1", url: "https://caloriest-api.comeodore.services/v1/recipe-image/up-1"
            )
        }
        let vm = makeVM(imageRepo: imageRepo)

        vm.setPhoto(makeImage())
        await entryGate.wait()
        await releaseGate.open()
        await vm.awaitPhotoUploads()

        XCTAssertEqual(
            vm.photo.uploadedURL, "https://caloriest-api.comeodore.services/v1/recipe-image/up-1",
            "Task spec: 'setPhoto → uploading → uploaded(url) on success'. Mutant: the resolved server url is " +
                "dropped and the local staged image URL (none exists) or a placeholder is used instead."
        )
        XCTAssertFalse(vm.photo.isUploading, "Once resolved, the state must no longer report .isUploading.")
    }

    func test_setPhoto_uploadThrows_resolvesToFailed_expectedFromSpec() async {
        let imageRepo = MockRecipeImageRepository()
        imageRepo.uploadHandler = { _ in throw RecipeImageError.offline }
        let vm = makeVM(imageRepo: imageRepo)
        let picked = makeImage()

        vm.setPhoto(picked)
        await vm.awaitPhotoUploads()

        XCTAssertTrue(
            vm.photo.isFailed,
            "Task spec: 'setPhoto → uploading → failed on error'. Mutant: a thrown upload error is swallowed and " +
                "the state silently reverts to .none, losing the retry affordance."
        )
        XCTAssertEqual(
            vm.photo.stagedImage, picked,
            ".failed must still carry the originally picked image so the UI can show it with a retry CTA."
        )
    }

    func test_retryPhotoUpload_afterFailure_reUploadsSameImage_canSucceed_expectedFromSpec() async {
        let imageRepo = MockRecipeImageRepository()
        var shouldFail = true
        imageRepo.uploadHandler = { _ in
            if shouldFail {
                throw RecipeImageError.offline
            }
            return UploadedRecipeImage(
                id: "retry-ok", url: "https://caloriest-api.comeodore.services/v1/recipe-image/retry-ok"
            )
        }
        let vm = makeVM(imageRepo: imageRepo)
        vm.setPhoto(makeImage())
        await vm.awaitPhotoUploads()
        XCTAssertTrue(vm.photo.isFailed, "Precondition: the first upload attempt failed.")

        shouldFail = false
        vm.retryPhotoUpload()
        await vm.awaitPhotoUploads()

        XCTAssertEqual(
            vm.photo.uploadedURL, "https://caloriest-api.comeodore.services/v1/recipe-image/retry-ok",
            "Task spec: 'retryPhotoUpload' must re-attempt the same failed image and can resolve to .uploaded on " +
                "a successful retry."
        )
        XCTAssertEqual(imageRepo.uploadCallCount, 2, "The retry must call upload again, not reuse a cached failure.")
    }

    func test_retryPhotoUpload_whenNotFailed_isNoOp_expectedFromSpec() {
        let vm = makeVM()

        vm.retryPhotoUpload()

        XCTAssertEqual(vm.photo, .none, "retryPhotoUpload with no failed photo (state is .none) must be a no-op.")
    }

    func test_removePhoto_clearsToNone_expectedFromSpec() async {
        let imageRepo = MockRecipeImageRepository()
        let vm = makeVM(imageRepo: imageRepo)
        vm.setPhoto(makeImage())
        await vm.awaitPhotoUploads()
        XCTAssertTrue(vm.photo.hasPhoto, "Precondition: a photo is staged.")

        vm.removePhoto()

        XCTAssertEqual(vm.photo, .none, "removePhoto must clear the state back to .none.")
    }

    func test_removePhoto_noExistingPhoto_isNoOp_expectedFromSpec() {
        let vm = makeVM()

        vm.removePhoto()

        XCTAssertEqual(vm.photo, .none, "removePhoto with no photo staged must be a safe no-op, never crash.")
    }

    func test_removePhoto_thenSave_doesNotAwaitTheDiscardedInFlightUpload_expectedFromSpec() async {
        let dishRepo = MockDishRepository()
        let imageRepo = MockRecipeImageRepository()
        let releaseGate = AsyncGate()
        imageRepo.uploadHandler = { _ in
            await releaseGate.wait()
            return UploadedRecipeImage(
                id: "stuck", url: "https://caloriest-api.comeodore.services/v1/recipe-image/stuck"
            )
        }
        let vm = makeRafDraft(repo: dishRepo, imageRepo: imageRepo)
        vm.setPhoto(makeImage())
        XCTAssertTrue(vm.photo.isUploading, "Precondition: the upload is in flight and gated open.")

        vm.removePhoto()

        let saved = await vm.save(uid: "uid-recipes", history: [])

        XCTAssertTrue(
            saved,
            "Task spec: 'removePhoto clears and a later save doesn't await it' — save() must complete promptly " +
                "even though the original upload's gate is still closed. If save() incorrectly awaited the " +
                "discarded task, this line would hang until the test times out."
        )
        XCTAssertNil(dishRepo.saveDishLastDish?.imageURL, "The removed photo must persist as nil imageURL.")

        await releaseGate.open()
    }

    // MARK: - BLOCKER-2 regression: editing a dish with a photo, replacement upload fails

    func test_buildDish_editingDishWithPhoto_failedReplacementUpload_keepsPreviousImageURL_blocker2Regression() async {
        let originalURL = "https://caloriest-api.comeodore.services/v1/recipe-image/orig123"
        let dish = Dish.makeMock(
            id: "dish-1", name: "Раф", imageURL: originalURL,
            ingredients: [DishIngredient.makeMock(name: "Espresso", grams: 40)], rawWeightG: 40
        )
        let imageRepo = MockRecipeImageRepository()
        imageRepo.uploadHandler = { _ in throw RecipeImageError.offline }
        let vm = RecipeDraftViewModel(dish: dish, dishRepository: MockDishRepository(), imageRepository: imageRepo)

        vm.setPhoto(makeImage())
        await vm.awaitPhotoUploads()
        XCTAssertTrue(vm.photo.isFailed, "Precondition: the replacement upload failed.")

        let built = vm.buildDish()

        XCTAssertEqual(
            built.imageURL, originalURL,
            "BLOCKER-2 regression: buildDish must keep the dish's PREVIOUS imageURL when a replacement photo " +
                "upload fails — the existing photo must never be silently dropped. " +
                "Mutant: resolvedImageURL returns nil for .failed instead of falling back to previousImageURL."
        )
    }

    func test_save_editingDishWithPhoto_failedReplacementUpload_keepsPreviousURL_outcomeKeptPrevious_blocker2() async {
        let originalURL = "https://caloriest-api.comeodore.services/v1/recipe-image/orig123"
        let dish = Dish.makeMock(
            id: "dish-1", name: "Раф", imageURL: originalURL,
            ingredients: [DishIngredient.makeMock(name: "Espresso", grams: 40)], rawWeightG: 40
        )
        let dishRepo = MockDishRepository()
        let imageRepo = MockRecipeImageRepository()
        imageRepo.uploadHandler = { _ in throw RecipeImageError.offline }
        let vm = RecipeDraftViewModel(dish: dish, dishRepository: dishRepo, imageRepository: imageRepo)
        vm.setPhoto(makeImage())

        let saved = await vm.save(uid: "uid-recipes", history: [])

        XCTAssertTrue(saved, "The recipe itself remains valid and must save even though the photo replacement failed.")
        XCTAssertEqual(
            dishRepo.saveDishLastDish?.imageURL, originalURL,
            "BLOCKER-2 regression: the committed dish must keep the previous photo url when the replacement " +
                "upload failed."
        )
        XCTAssertEqual(
            vm.photoSaveOutcome, .keptPrevious,
            "Task spec: 'kept-previous case → .keptPrevious' — photoSaveOutcome must report .keptPrevious, " +
                "distinguishing this from a brand-new recipe's .dropped outcome."
        )
        await vm.photoCleanupTask?.value
        XCTAssertEqual(
            imageRepo.deleteCallCount, 0,
            "BLOCKER-2 regression: cleanup must never delete the previous id when the previous photo is the one " +
                "actually being kept and saved (savedId == the previous id)."
        )
    }

    func test_save_editingDishWithPhoto_explicitRemovePhoto_savesNilImageURL_andCleansPreviousId_expectedFromSpec() async {
        let originalURL = "https://caloriest-api.comeodore.services/v1/recipe-image/orig123"
        let dish = Dish.makeMock(
            id: "dish-1", name: "Раф", imageURL: originalURL,
            ingredients: [DishIngredient.makeMock(name: "Espresso", grams: 40)], rawWeightG: 40
        )
        let dishRepo = MockDishRepository()
        let imageRepo = MockRecipeImageRepository()
        let vm = RecipeDraftViewModel(dish: dish, dishRepository: dishRepo, imageRepository: imageRepo)

        vm.removePhoto()
        let saved = await vm.save(uid: "uid-recipes", history: [])

        XCTAssertTrue(saved, "A valid draft with the photo explicitly removed must still save.")
        XCTAssertNil(
            dishRepo.saveDishLastDish?.imageURL,
            "Task spec: 'explicit removePhoto then save → imageURL nil' — the committed dish must have no photo."
        )
        await vm.photoCleanupTask?.value
        XCTAssertEqual(
            imageRepo.deleteCallCount, 1,
            "Task spec: 'the previous id IS cleaned' — the orphaned previous photo must be deleted after the save commits."
        )
        XCTAssertEqual(
            imageRepo.deletedIds, ["orig123"],
            "The exact previous id, extracted from the ORIGINAL dish.imageURL, must be the one deleted."
        )
    }

    func test_setPhoto_multiPickAThenB_onlyBSaved_andASOrphanedIdCleaned_expectedFromSpec() async throws {
        let dishRepo = MockDishRepository()
        let imageRepo = MockRecipeImageRepository()
        let imageA = makeImage(size: CGSize(width: 10, height: 10))
        let imageB = makeImage(size: CGSize(width: 90, height: 90))
        let sizeA = try XCTUnwrap(RecipePhotoEncoder.jpegData(from: imageA)?.count)
        let sizeB = try XCTUnwrap(RecipePhotoEncoder.jpegData(from: imageB)?.count)
        XCTAssertNotEqual(sizeA, sizeB, "Precondition: the two picked images must encode to distinguishable byte sizes.")
        let aGate = AsyncGate()
        let bGate = AsyncGate()
        let urlA = "https://caloriest-api.comeodore.services/v1/recipe-image/id-A"
        let urlB = "https://caloriest-api.comeodore.services/v1/recipe-image/id-B"
        imageRepo.uploadHandler = { data in
            if data.count == sizeA {
                await aGate.wait()
                return UploadedRecipeImage(id: "id-A", url: urlA)
            }
            await bGate.wait()
            return UploadedRecipeImage(id: "id-B", url: urlB)
        }
        let vm = makeRafDraft(repo: dishRepo, imageRepo: imageRepo)

        vm.setPhoto(imageA)
        vm.setPhoto(imageB)
        await bGate.open()
        await aGate.open()

        let saved = await vm.save(uid: "uid-recipes", history: [])

        XCTAssertTrue(saved, "A valid draft with a resolved second photo pick must save.")
        XCTAssertEqual(
            dishRepo.saveDishLastDish?.imageURL, urlB,
            "Task spec: 'multi-pick (A then B) → only B saved' — the SECOND pick's uploaded url must be the one " +
                "persisted, even though A's upload also eventually resolves in the background."
        )
        await vm.photoCleanupTask?.value
        XCTAssertEqual(
            imageRepo.deletedIds, ["id-A"],
            "Task spec: 'A's id cleaned' — the first pick's orphaned uploaded id must be deleted after save, while " +
                "B's id (the one actually saved) must survive."
        )
    }

    func test_save_awaitsInFlightUpload_beforeCallingDishRepository_expectedFromSpec() async {
        let dishRepo = MockDishRepository()
        let imageRepo = MockRecipeImageRepository()
        let entered = AsyncGate()
        let releaseGate = AsyncGate()
        imageRepo.uploadHandler = { _ in
            await entered.open()
            await releaseGate.wait()
            return UploadedRecipeImage(
                id: "slow-id", url: "https://caloriest-api.comeodore.services/v1/recipe-image/slow-id"
            )
        }
        let vm = makeRafDraft(repo: dishRepo, imageRepo: imageRepo)
        vm.setPhoto(makeImage())
        await entered.wait()

        let saveTask = Task { await vm.save(uid: "uid-recipes", history: []) }
        try? await Task.sleep(for: .milliseconds(150))
        XCTAssertEqual(
            dishRepo.saveDishCallCount, 0,
            "Task spec: 'save awaits in-flight upload' — the dish repository must not be called while the photo " +
                "upload is still pending."
        )

        await releaseGate.open()
        let saved = await saveTask.value

        XCTAssertTrue(saved, "save() completes once the awaited upload resolves.")
        XCTAssertEqual(
            dishRepo.saveDishLastDish?.imageURL, "https://caloriest-api.comeodore.services/v1/recipe-image/slow-id",
            "The resolved upload's url must be the one actually committed once save() proceeds."
        )
    }

    func test_save_newRecipe_failedUpload_savesNilImageURL_andOutcomeDropped_expectedFromSpec() async {
        let dishRepo = MockDishRepository()
        let imageRepo = MockRecipeImageRepository()
        imageRepo.uploadHandler = { _ in throw RecipeImageError.offline }
        let vm = makeRafDraft(repo: dishRepo, imageRepo: imageRepo)
        vm.setPhoto(makeImage())

        let saved = await vm.save(uid: "uid-recipes", history: [])

        XCTAssertTrue(saved, "The recipe itself is still valid and must save even though the photo upload failed.")
        XCTAssertNil(
            dishRepo.saveDishLastDish?.imageURL,
            "Task spec: 'failed upload on a NEW recipe → dish saves with imageURL nil' — there is no previous " +
                "photo to fall back to."
        )
        XCTAssertEqual(
            vm.photoSaveOutcome, .dropped,
            "Task spec: 'photoSaveOutcome == .dropped' for a brand-new recipe whose only photo attempt failed."
        )
    }

    func test_replacedPhoto_staysOnTheServer_forPastEntriesAndSharedCopies() async {
        let imageRepo = MockRecipeImageRepository()
        let vm = RecipeDraftViewModel(
            dish: .makeMock(
                imageURL: "https://caloriest-api.comeodore.services/v1/recipe-image/orig123",
                ingredients: [.makeMock(grams: 100)]
            ),
            dishRepository: MockDishRepository(),
            imageRepository: imageRepo
        )
        vm.setPhoto(makeImage())
        await vm.awaitPhotoUploads()

        let saved = await vm.save(uid: "u", history: [])
        await vm.photoCleanupTask?.value

        XCTAssertTrue(saved)
        XCTAssertEqual(imageRepo.deletedIds, [])
    }

    func test_save_givesUpOnAPhotoThatDoesNotArrive_andSaysSo() async {
        let gate = AsyncGate()
        let imageRepo = MockRecipeImageRepository()
        imageRepo.uploadHandler = { _ in
            await gate.wait()
            return UploadedRecipeImage(id: "late", url: "https://caloriest-api.comeodore.services/v1/recipe-image/late")
        }
        let vm = makeRafDraft(repo: MockDishRepository(), imageRepo: imageRepo)
        vm.photoWait = .milliseconds(50)
        vm.setPhoto(makeImage())
        let finished = expectation(description: "saved")

        Task {
            let saved = await vm.save(uid: "u", history: [])
            XCTAssertTrue(saved)
            finished.fulfill()
        }

        await fulfillment(of: [finished], timeout: 2)
        XCTAssertEqual(vm.photoSaveOutcome, .dropped)
        await gate.open()
        await vm.photoCleanupTask?.value
        XCTAssertEqual(imageRepo.deletedIds, ["late"])
    }

    func test_isDirty_photoPick_flipsDirty_clearsOnRemove_expectedFromSpec() async {
        let imageRepo = MockRecipeImageRepository()
        let vm = makeVM(imageRepo: imageRepo)
        XCTAssertFalse(vm.isDirty, "A fresh draft with no photo starts clean.")

        vm.setPhoto(makeImage())
        XCTAssertTrue(
            vm.isDirty,
            "Task spec: 'isDirty tracks ... photo changes' — picking a photo (even mid-upload) must flip the " +
                "draft dirty immediately, since Signature.photo differentiates .none from .staged/.uploaded."
        )

        await vm.awaitPhotoUploads()
        XCTAssertTrue(vm.isDirty, "The draft stays dirty once the photo resolves to .uploaded.")

        vm.removePhoto()
        XCTAssertFalse(vm.isDirty, "Removing the photo returns to the fresh-draft (.none) baseline, clean again.")
    }

    func test_isDirty_editModeWithExistingPhoto_removePhoto_flipsDirty_expectedFromSpec() {
        let originalURL = "https://caloriest-api.comeodore.services/v1/recipe-image/orig123"
        let dish = Dish.makeMock(
            id: "d1", name: "Раф", imageURL: originalURL,
            ingredients: [DishIngredient.makeMock(name: "Espresso", grams: 40)], rawWeightG: 40
        )
        let vm = RecipeDraftViewModel(
            dish: dish, dishRepository: MockDishRepository(), imageRepository: MockRecipeImageRepository()
        )
        XCTAssertFalse(vm.isDirty, "An untouched edit of a dish with an existing photo starts clean.")

        vm.removePhoto()

        XCTAssertTrue(
            vm.isDirty,
            "Removing an existing baseline photo (.uploaded(url) → .none) must flip the draft dirty, mirroring a " +
                "row grams edit diverging from the loaded baseline."
        )
    }

    func test_removedPhoto_isNotDeleted_whenAnotherRecipeShowsTheSameOne() async {
        let dish = Dish.makeMock(
            id: "dish-1", name: "Раф", imageURL: "https://caloriest-api.comeodore.services/v1/recipe-image/shared1",
            ingredients: [DishIngredient.makeMock(name: "Espresso", grams: 40)], rawWeightG: 40
        )
        let dishRepo = MockDishRepository()
        dishRepo.photoIdsInUse = ["shared1"]
        let imageRepo = MockRecipeImageRepository()
        let vm = RecipeDraftViewModel(dish: dish, dishRepository: dishRepo, imageRepository: imageRepo)

        vm.removePhoto()
        let saved = await vm.save(uid: "uid-recipes", history: [])
        await vm.photoCleanupTask?.value

        XCTAssertTrue(saved)
        XCTAssertEqual(imageRepo.deleteCallCount, 0)
    }

    func test_recipeDiscarded_whileSavingWaitsForThePhoto_isNotSaved() async {
        let dishRepo = MockDishRepository()
        let imageRepo = MockRecipeImageRepository()
        let uploadStarted = expectation(description: "upload started")
        let gate = AsyncGate()
        imageRepo.uploadHandler = { _ in
            uploadStarted.fulfill()
            await gate.wait()
            return UploadedRecipeImage(id: "late", url: "https://caloriest-api.comeodore.services/v1/recipe-image/late")
        }
        let vm = makeRafDraft(repo: dishRepo, imageRepo: imageRepo)
        vm.setPhoto(makeImage())
        let saving = Task { await vm.save(uid: "uid-recipes", history: []) }
        await fulfillment(of: [uploadStarted], timeout: 5)
        await pollUntil { vm.saving }

        vm.discard()
        await gate.open()
        let saved = await saving.value

        XCTAssertFalse(saved)
        XCTAssertFalse(vm.saving)
        XCTAssertEqual(dishRepo.saveDishCallCount, 0)
    }
}
