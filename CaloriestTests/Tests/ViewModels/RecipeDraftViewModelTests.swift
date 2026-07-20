import XCTest
@testable import Caloriest

@MainActor
final class RecipeDraftViewModelTests: BaseTestCase {

    private func makeVM(repo: MockDishRepository = MockDishRepository()) -> RecipeDraftViewModel {
        RecipeDraftViewModel(dishRepository: repo)
    }

    private func rafIngredients() -> [Ingredient] {
        [
            Ingredient.makeMock(
                id: "ing-espresso", name: "Espresso",
                per100g: CachedMacros(kcal: 5, p: 0.1, f: 0, c: 0.8),
                imageURL: "https://caloriest-api.comeodore.services/v1/image/espresso"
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

    private func makeRafDraft(repo: MockDishRepository = MockDishRepository()) -> RecipeDraftViewModel {
        let vm = makeVM(repo: repo)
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
                "Ingredient. Catches: the field being dropped when building a draft row."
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
                "DishIngredient snapshot end-to-end (CLAUDE.md §6 'frozen at save'). " +
                "Catches: buildDish dropping imageURL for the ingredient snapshot."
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
                "from the picked Ingredient, mirroring imageURL. Catches: the field being dropped when " +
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
                "the frozen DishIngredient snapshot, mirroring imageURL end-to-end. " +
                "Catches: buildDish dropping source while still carrying imageURL."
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
                "from the loaded DishIngredient snapshot when editing an existing recipe, mirroring imageURL. " +
                "Catches: the edit-mode loader dropping source while imageURL survives."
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
                "DishIngredient snapshot when editing an existing recipe. " +
                "Catches: the edit-mode loader dropping imageURL."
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
        XCTAssertFalse(vm.cookedDraftWarn,
                       "PROTOTYPE_SPEC.md Step 3: a plausible draft shows no warning.")
        XCTAssertEqual(vm.per100g.kcal, 206.0363636, accuracy: 0.001,
                       "recipes.md §4 Sheet-Pan fixture: per100g.kcal = 2266.4 × 100 / 1100 = 206.036….")
    }

    func test_setCookedText_implausibleValue_doesNotChangeCommitted_previewHolds_perPrototypeStep3() {
        let vm = makeSheetPanDraft()
        vm.setCookedText("1100")
        vm.setCookedText("9")
        XCTAssertEqual(vm.cookedWeightG, 1100,
                       "PROTOTYPE_SPEC.md Step 3: 'the typed value is NOT committed (preview holds the last " +
                           "plausible state)' — 9 g is below 25% of raw 1400.")
        XCTAssertEqual(vm.cookedWeightText, "9",
                       "PROTOTYPE_SPEC.md Step 3: the field keeps showing what the user typed while it is implausible.")
        XCTAssertTrue(vm.cookedDraftWarn,
                      "PROTOTYPE_SPEC.md Step 3: value + footer caption turn red while the draft is implausible.")
        XCTAssertEqual(vm.per100g.kcal, 206.0363636, accuracy: 0.001,
                       "PROTOTYPE_SPEC.md Step 3: the preview keeps the last committed 1100 g density.")
    }

    func test_commitCookedOnBlur_implausibleDraft_revertsToCommittedAndFiresPulse_perPrototypeStep3() {
        let vm = makeSheetPanDraft()
        vm.setCookedText("1100")
        vm.setCookedText("9")
        let pulseBefore = vm.cookedRevertPulse
        vm.commitCookedOnBlur()
        XCTAssertEqual(vm.cookedWeightText, "1100",
                       "PROTOTYPE_SPEC.md Step 3: an implausible draft 'reverts on blur' to the last committed value.")
        XCTAssertEqual(vm.cookedWeightG, 1100,
                       "PROTOTYPE_SPEC.md Step 3: the committed value survives the revert.")
        XCTAssertEqual(vm.cookedRevertPulse, pulseBefore + 1,
                       "CLAUDE.md §11.4.2: the revert is the allowlisted numeric-clamp .warning haptic site — " +
                           "the pulse counter drives .sensoryFeedback exactly once per revert.")
    }

    func test_commitCookedOnBlur_implausibleDraft_noPriorCommit_revertsToEmpty_perPrototypeStep3() {
        let vm = makeSheetPanDraft()
        vm.setCookedText("9")
        vm.commitCookedOnBlur()
        XCTAssertEqual(vm.cookedWeightText, "",
                       "PROTOTYPE_SPEC.md Step 3: with no prior committed value the revert lands on the empty " +
                           "(Optional) placeholder state.")
        XCTAssertNil(vm.cookedWeightG,
                     "recipes.md §1.1: still a FIXED recipe — nothing was ever committed.")
    }

    func test_commitCookedOnBlur_emptyText_commitsNil_fixedMode_perPrototypeStep3() {
        let vm = makeSheetPanDraft()
        vm.setCookedText("1100")
        vm.setCookedText("")
        vm.commitCookedOnBlur()
        XCTAssertNil(vm.cookedWeightG,
                     "PROTOTYPE_SPEC.md Step 3: clearing the field and blurring returns the recipe to FIXED (nil).")
        XCTAssertEqual(vm.cookedWeightText, "",
                       "PROTOTYPE_SPEC.md Step 3: the field stays empty after the nil commit.")
    }

    func test_setCookedText_sanitizesToDigitsAndCapsAtFiveDigits() {
        let vm = makeSheetPanDraft()
        vm.setCookedText("1a1.0b0")
        XCTAssertEqual(vm.cookedWeightText, "11.0",
                       "Plan §A (Phase 2): the cooked field is now precision=1 — letters stripped, " +
                           "dot is the separator; digits before + one decimal digit preserved: '1a1.0b0' → '11.0'. " +
                           "Mutant: precision=0 would strip the decimal part and return '11'.")
        vm.setCookedText("123456")
        XCTAssertEqual(vm.cookedWeightText, "12345",
                       "recipes.md §4: cookedWeightG caps at 20000 — the field truncates to 5 integer digits as typed.")
    }

    func test_setGrams_sanitizesToDigitsAndCapsAtFourDigits() {
        let vm = makeVM()
        vm.appendIngredients([Ingredient.makeMock(id: "ing-1", name: "Espresso")])
        let rowId = vm.rows[0].rowId
        vm.setGrams(rowId: rowId, text: "4g0!")
        XCTAssertEqual(vm.rows[0].gramsText, "40",
                       "PROTOTYPE_SPEC.md Step 2: the grams chip is a numberPad field — non-digits never land.")
        vm.setGrams(rowId: rowId, text: "123456")
        XCTAssertEqual(vm.rows[0].gramsText, "1234",
                       "recipes.md §4: grams cap at 5000 — the field truncates to 4 digits as typed.")
    }

    func test_sanitizedGrams_exactlyFourDigits_returnsUnchanged_expectedFromSpec() {
        XCTAssertEqual(
            RecipeDraftViewModel.sanitizedGrams("1234"),
            "1234",
            "CLAUDE.md §7.7 maxGramsDigits=4: a 4-digit string is the boundary and must pass unchanged. " +
                "Mutant: prefix(3) would drop the 4th digit and return '123'."
        )
    }

    func test_sanitizedGrams_fiveDigits_truncatesToFour_expectedFromSpec() {
        XCTAssertEqual(
            RecipeDraftViewModel.sanitizedGrams("12345"),
            "1234",
            "CLAUDE.md §7.7 maxGramsDigits=4: the 5th digit must be dropped — this is the core of bug 2/4. " +
                "Mutant: missing prefix cap returns '12345' in full, allowing values > 9999 to enter the field."
        )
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

    func test_sanitizedGrams_leadingZeroPadded_preservesAllDigits_expectedFromSpec() {
        XCTAssertEqual(
            RecipeDraftViewModel.sanitizedGrams("0050"),
            "0050",
            "CLAUDE.md §7.7: sanitizer does digit-filter + prefix only — no numeric normalisation. " +
                "Leading zeros are preserved as typed so the user sees their exact input. " +
                "Mutant: Int-conversion normalisation strips leading zeros and returns '50'."
        )
    }

    func test_sanitizedCooked_exactlyFiveDigits_returnsUnchanged_expectedFromSpec() {
        XCTAssertEqual(
            RecipeDraftViewModel.sanitizedCooked("12345"),
            "12345",
            "CLAUDE.md §7.7 maxCookedDigits=5: a 5-digit string is the boundary and must pass unchanged. " +
                "Mutant: prefix(4) would drop the 5th digit and return '1234'."
        )
    }

    func test_sanitizedCooked_sixDigits_truncatesToFive_expectedFromSpec() {
        XCTAssertEqual(
            RecipeDraftViewModel.sanitizedCooked("123456"),
            "12345",
            "CLAUDE.md §7.7 maxCookedDigits=5: the 6th digit must be dropped. " +
                "Mutant: missing prefix cap returns '123456', allowing cookedWeightG > 99999 to be parsed."
        )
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
        XCTAssertNil(
            dish?.imageURL,
            "Task spec: Dish gained imageURL replacing the removed emoji field, but the recipe builder has no " +
                "photo-capture step (CLAUDE.md recipes scope: Name → Ingredients → Review) — " +
                "RecipeDraftViewModel.buildDish sources dish-level imageURL only from editingDish?.imageURL, " +
                "never inherited from any ingredient row's imageURL. A freshly created dish (editingDish == nil) " +
                "must have imageURL == nil. Catches: buildDish reviving the old emoji-inheritance-from-first-row " +
                "behavior for imageURL instead of leaving create-mode dishes imageless."
        )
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
            imageURL: "https://caloriest-api.comeodore.services/v1/image/raf-coffee",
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
        XCTAssertEqual(
            repo.saveDishLastDish?.imageURL,
            "https://caloriest-api.comeodore.services/v1/image/raf-coffee",
            "Task spec: edit mode keeps the dish's existing imageURL seed — RecipeDraftViewModel.buildDish sources " +
                "'imageURL: editingDish?.imageURL', the direct replacement for the old emoji-preservation behavior. " +
                "Catches: imageURL being dropped/reset to nil on every edit save."
        )
    }
}
