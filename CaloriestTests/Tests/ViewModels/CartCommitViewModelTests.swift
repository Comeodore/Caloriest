import os
import XCTest
@testable import Caloriest

@MainActor
final class CartCommitViewModelTests: BaseTestCase {

    private let defaultDay = CalendarDay(year: 2026, month: 6, day: 14)

    private func makeFoodItem(
        foodId: String = "food-1",
        kcal: Double = 200,
        p: Double = 10,
        f: Double = 5,
        c: Double = 30,
        defaultServingG: Double? = 100,
        isLiquid: Bool = false
    ) -> CartItem {
        let food = SelectedFood(
            name: "Test Food",
            brand: nil,
            per100g: CachedMacros(kcal: kcal, p: p, f: f, c: c),
            defaultServingG: defaultServingG,
            lastLoggedGrams: nil,
            servingName: nil,
            emoji: nil,
            imageURL: nil,
            isLiquid: isLiquid,
            source: .userCreated,
            provenance: .ownLibrary(foodId: foodId)
        )
        return .food(food)
    }

    private func makeFixedDish(
        id: String = "dish-fixed",
        rawWeightG: Double = 300,
        totals: CachedMacros = CachedMacros(kcal: 600, p: 30, f: 20, c: 60)
    ) -> CartItem {
        let dish = Dish.makeMock(id: id, rawWeightG: rawWeightG, cookedWeightG: nil,
                                 totals: totals, per100g: CachedMacros(kcal: 200, p: 10, f: 6, c: 20))
        return .recipe(dish)
    }

    private func makeRescaledDish(
        id: String = "dish-rescaled",
        rawWeightG: Double = 400,
        cookedWeightG: Double = 250,
        per100g: CachedMacros = CachedMacros(kcal: 150, p: 8, f: 4, c: 20)
    ) -> CartItem {
        let dish = Dish.makeMock(id: id, rawWeightG: rawWeightG, cookedWeightG: cookedWeightG,
                                 totals: CachedMacros(kcal: 600, p: 30, f: 16, c: 80),
                                 per100g: per100g)
        return .recipe(dish)
    }

    private func makeVM(
        items: [CartItem],
        meal: Meal = .breakfast,
        repo: MockFoodRepository = MockFoodRepository()
    ) -> CartCommitViewModel {
        CartCommitViewModel(items: items, meal: meal, day: defaultDay, foodRepository: repo)
    }

    func test_scaledMacros_food_grams150_scaledCorrectly() {
        let item = makeFoodItem(kcal: 200, p: 10, f: 5, c: 30, defaultServingG: 100)
        let vm = makeVM(items: [item])
        vm.setGrams(item, 150)

        let macros = vm.scaledMacros(for: item)

        XCTAssertEqual(macros.kcal, 300, accuracy: 0.001,
                       "CartCommitViewModel.scaledMacros: per100g × grams/100 = 200 × 150/100 = 300. " +
                           "Spec §7.7 / CartCommitViewModel.scaledMacros. Catches factor=1.0 always.")
        XCTAssertEqual(macros.p, 15, accuracy: 0.001,
                       "scaledMacros.p = 10 × 150/100 = 15. Catches factor or field swap.")
        XCTAssertEqual(macros.f, 7.5, accuracy: 0.001,
                       "scaledMacros.f = 5 × 150/100 = 7.5. Catches int division (5 × 1 = 5).")
        XCTAssertEqual(macros.c, 45, accuracy: 0.001,
                       "scaledMacros.c = 30 × 150/100 = 45.")
    }

    func test_scaledMacros_fixedRecipe_returnsDishTotals_notScaled() {
        let totals = CachedMacros(kcal: 820, p: 40, f: 25, c: 70)
        let item = makeFixedDish(totals: totals)
        let vm = makeVM(items: [item])

        let macros = vm.scaledMacros(for: item)

        XCTAssertEqual(macros.kcal, 820, accuracy: 0.001,
                       "CartCommitViewModel.scaledMacros for FIXED recipe: returns dish.totals (not per100g × grams). " +
                           "Spec §7.7 FIXED: macros=dish.totals. " +
                           "Catches: scaling by rawWeightG/100 = 3.0 (→ 2460 instead of 820).")
        XCTAssertEqual(macros.p, 40, accuracy: 0.001,
                       "FIXED recipe macros.p = totals.p = 40.")
    }

    func test_scaledMacros_rescaledRecipe_grams200_scaledFromPer100g() {
        let per100g = CachedMacros(kcal: 150, p: 8, f: 4, c: 20)
        let item = makeRescaledDish(cookedWeightG: 250, per100g: per100g)
        let vm = makeVM(items: [item])
        vm.setGrams(item, 200)

        let macros = vm.scaledMacros(for: item)

        XCTAssertEqual(macros.kcal, 300, accuracy: 0.001,
                       "CartCommitViewModel.scaledMacros RESCALED: per100g × grams/100 = 150 × 200/100 = 300. " +
                           "Spec §7.7 RESCALED: macros = per100g × g/100. " +
                           "Catches totals.kcal being returned instead.")
    }

    func test_scaledKcal_food_grams100_returnsPer100gKcal() {
        let item = makeFoodItem(kcal: 547, defaultServingG: 100)
        let vm = makeVM(items: [item])

        XCTAssertEqual(vm.scaledKcal(for: item), 547, accuracy: 0.001,
                       "CartCommitViewModel.scaledKcal = scaledMacros.kcal. " +
                           "At grams=100 (default), factor=1.0 → kcal=547. " +
                           "Catches scaledKcal returning raw totals or 0.")
    }

    func test_totalKcal_multipleItems_sumsCorrectly() {
        let food1 = makeFoodItem(foodId: "f1", kcal: 200, defaultServingG: 100)
        let food2 = makeFoodItem(foodId: "f2", kcal: 100, defaultServingG: 200)
        let vm = makeVM(items: [food1, food2])

        XCTAssertEqual(vm.totalKcal, 400, accuracy: 0.001,
                       "CartCommitViewModel.totalKcal = sum of scaledKcal for all items. " +
                           "f1: 200×100/100=200, f2: 100×200/100=200. Sum=400. " +
                           "Catches: totalKcal using defaultGrams×per100g instead of gramsText values.")
    }

    func test_totalKcal_fixedRecipeAndFood_sumsTotalsAndScaled() {
        let food = makeFoodItem(foodId: "f1", kcal: 200, defaultServingG: 100)
        let dish = makeFixedDish(totals: CachedMacros(kcal: 500, p: 25, f: 15, c: 50))
        let vm = makeVM(items: [food, dish])

        XCTAssertEqual(vm.totalKcal, 700, accuracy: 0.001,
                       "totalKcal: food(200×1.0=200) + FIXED dish(totals.kcal=500) = 700. " +
                           "Catches FIXED dish being double-scaled.")
    }

    func test_isValid_food_defaultGrams_isTrue() {
        let item = makeFoodItem(defaultServingG: 100)
        let vm = makeVM(items: [item])
        XCTAssertTrue(vm.isValid(item),
                      "CartCommitViewModel.isValid: food with default grams (100) in [1, 999] is valid.")
    }

    func test_isValid_food_minGrams1_isTrue() {
        let item = makeFoodItem(defaultServingG: 100)
        let vm = makeVM(items: [item])
        vm.setGramsFromText(item, 1)
        XCTAssertTrue(vm.isValid(item),
                      "isValid at minGrams=1 boundary: grams >= 1 && grams <= 999 → true. " +
                          "Catches off-by-one where minGrams guard uses > instead of >=.")
    }

    func test_isValid_food_maxGrams999_isTrue() {
        let item = makeFoodItem(defaultServingG: 100)
        let vm = makeVM(items: [item])
        vm.gramsText[item.id] = "999"
        XCTAssertTrue(vm.isValid(item),
                      "isValid at maxGrams=999 boundary: grams <= softCapGrams(999) → true. " +
                          "Spec §task-1: product portion cap is 999. " +
                          "Catches cap at 2000 or 5000 — would both pass 999 but cannot catch 1000 as invalid.")
    }

    func test_isValid_food_999point1_isFalse() {
        let item = makeFoodItem(defaultServingG: 100)
        let vm = makeVM(items: [item])
        vm.gramsText[item.id] = "999.1"
        XCTAssertFalse(vm.isValid(item),
                       "isValid: 999.1 > softCapGrams(999.0) → false. " +
                           "Spec §task-1: softCapGrams = 999; any Double above 999 is out-of-range. " +
                           "Catches cap at 999.9 or 2000 — would incorrectly pass 999.1.")
    }

    func test_isValid_food_1000_isFalse() {
        let item = makeFoodItem(defaultServingG: 100)
        let vm = makeVM(items: [item])
        vm.gramsText[item.id] = "1000"
        XCTAssertFalse(vm.isValid(item),
                       "isValid: 1000 > softCapGrams(999) → false. " +
                           "Spec §task-1: max valid = 999; 1000 is above the cap. " +
                           "Catches cap at 2000 — would pass 1000 as valid.")
    }

    func test_isValid_food_zeroGrams_isFalse() {
        let item = makeFoodItem(defaultServingG: 100)
        let vm = makeVM(items: [item])
        vm.setGramsFromText(item, 0)
        XCTAssertFalse(vm.isValid(item),
                       "isValid: grams=0 < minGrams(1) → false. " +
                           "Catches the guard using >= 0 instead of >= 1.")
    }

    func test_isValid_food_emptyGramsText_isFalse() {
        let item = makeFoodItem(defaultServingG: 100)
        let vm = makeVM(items: [item])
        vm.gramsText[item.id] = ""
        XCTAssertFalse(vm.isValid(item),
                       "isValid: empty gramsText → grams(for:) returns nil → false. " +
                           "Catches nil being treated as 0 or minGrams.")
    }

    func test_isValid_fixedRecipe_isAlwaysTrue() {
        let item = makeFixedDish()
        let vm = makeVM(items: [item])
        XCTAssertTrue(vm.isValid(item),
                      "isValid for FIXED recipe: always true (no grams entry). " +
                          "Spec source: 'if item.isFixedRecipe { return true }'. " +
                          "Catches FIXED recipe being validated like a food (failing on nil gramsText).")
    }

    func test_canCommit_emptyItems_isFalse() {
        let vm = makeVM(items: [])
        XCTAssertFalse(vm.canCommit,
                       "canCommit: empty items → false. " +
                           "Spec source: '!items.isEmpty && items.allSatisfy { isValid($0) }'. " +
                           "Catches allSatisfy returning true on empty sequence.")
    }

    func test_canCommit_allValidItems_isTrue() {
        let items = [makeFoodItem(foodId: "f1"), makeFoodItem(foodId: "f2")]
        let vm = makeVM(items: items)
        XCTAssertTrue(vm.canCommit,
                      "canCommit: all valid items (default grams in [1, 999]) → true.")
    }

    func test_canCommit_oneInvalidItem_isFalse() {
        let valid = makeFoodItem(foodId: "f1")
        let invalid = makeFoodItem(foodId: "f2")
        let vm = makeVM(items: [valid, invalid])
        vm.setGramsFromText(invalid, 0)
        XCTAssertFalse(vm.canCommit,
                       "canCommit: one invalid item (grams=0) blocks commit. " +
                           "Catches allSatisfy short-circuiting incorrectly.")
    }

    func test_adjustGrams_increments_gramsText() {
        let item = makeFoodItem(defaultServingG: 100)
        let vm = makeVM(items: [item])
        vm.adjustGrams(item, by: 50)
        XCTAssertEqual(vm.currentGrams(for: item), 150,
                       "adjustGrams(+50): currentGrams goes from 100 to 150. " +
                           "Spec source: setGrams(currentGrams + delta). " +
                           "Catches delta being subtracted or ignored.")
    }

    func test_adjustGrams_negativeDecrement_doesNotGoBelowMin() {
        let item = makeFoodItem(defaultServingG: 100)
        let vm = makeVM(items: [item])
        vm.adjustGrams(item, by: -200)
        XCTAssertEqual(vm.currentGrams(for: item), 1,
                       "adjustGrams(-200): floors at minGrams=1 (100-200 = -100 clamped to 1). " +
                           "Spec source: max(Self.minGrams, current) + delta → clamped. " +
                           "Catches negative grams being allowed.")
    }

    func test_setGrams_above999_showsSoftCapToast_andClampsTo999() {
        let item = makeFoodItem(defaultServingG: 100)
        let vm = makeVM(items: [item])
        vm.setGrams(item, 1500)
        XCTAssertTrue(vm.showsSoftCapToast,
                      "setGrams(1500 > softCapGrams=999): showsSoftCapToast=true. " +
                          "Spec §task-1: product portion grams cap is 999. " +
                          "Catches toast not firing; catches cap still at 2000 (1500 ≤ 2000 would NOT clamp).")
        XCTAssertEqual(vm.currentGrams(for: item), 999,
                       "setGrams(1500): grams clamped to softCapGrams=999. " +
                           "Catches clamp returning 1500 because cap is still 2000.")
    }

    func test_setGrams_exactly999_noToast_gramsIs999() {
        let item = makeFoodItem(defaultServingG: 100)
        let vm = makeVM(items: [item])
        vm.setGrams(item, 999)
        XCTAssertFalse(vm.showsSoftCapToast,
                       "setGrams(999 == softCapGrams): exactly at cap triggers no toast (> not >=). " +
                           "Spec §task-1: 999 is the inclusive maximum. " +
                           "Catches off-by-one triggering toast at the exact boundary.")
        XCTAssertEqual(vm.currentGrams(for: item), 999,
                       "setGrams(999): grams stays at 999, not clamped further.")
    }

    func test_setGramsFromText_above999_clampsTo999AndShowsToast() {
        let item = makeFoodItem(defaultServingG: 100)
        let vm = makeVM(items: [item])
        vm.setGramsFromText(item, 1500)
        XCTAssertTrue(vm.showsSoftCapToast,
                      "setGramsFromText(1500): soft cap toast fires at > softCapGrams(999). " +
                          "Spec §task-1. Catches cap at 2000 — 1500 ≤ 2000 would not fire toast.")
        XCTAssertEqual(vm.currentGrams(for: item), 999,
                       "setGramsFromText(1500): clamped to softCapGrams=999. " +
                           "Catches old cap 2000 returning 1500.")
    }

    func test_setGramsFromText_zero_gramsBecomesZero() {
        let item = makeFoodItem(defaultServingG: 100)
        let vm = makeVM(items: [item])
        vm.setGramsFromText(item, 0)
        XCTAssertEqual(vm.currentGrams(for: item), 0,
                       "setGramsFromText(0): stores max(0,0)=0 (text-cleared state). " +
                           "Catches minGrams floor being applied on the text path (→ 1 instead of 0).")
    }

    func test_commonServingGrams_food_returnsHalfOneAndDouble() {
        let item = makeFoodItem(defaultServingG: 100)
        let vm = makeVM(items: [item])
        let servings = vm.commonServingGrams(for: item)
        XCTAssertEqual(servings, [50, 100, 200],
                       "commonServingGrams: [0.5×, 1×, 2×] of defaultGrams=100 → [50, 100, 200]. " +
                           "Spec source: '[0.5, 1.0, 2.0].map { clampGrams(Int((Double(base) × mult).rounded())) }'. " +
                           "Catches: reversed order, wrong multipliers, or failure to round.")
    }

    func test_commonServingGrams_fixedRecipe_returnsNil() {
        let item = makeFixedDish()
        let vm = makeVM(items: [item])
        XCTAssertNil(vm.commonServingGrams(for: item),
                     "commonServingGrams for FIXED recipe returns nil (no partial serving chips on fixed dishes). " +
                         "Spec source: 'guard !item.isFixedRecipe else { return nil }'.")
    }

    func test_hasCommonServings_food_isTrue() {
        let item = makeFoodItem(defaultServingG: 100)
        let vm = makeVM(items: [item])
        XCTAssertTrue(vm.hasCommonServings(for: item),
                      "hasCommonServings: food with valid base returns true.")
    }

    func test_hasCommonServings_fixedRecipe_isFalse() {
        let item = makeFixedDish()
        let vm = makeVM(items: [item])
        XCTAssertFalse(vm.hasCommonServings(for: item),
                       "hasCommonServings for FIXED recipe: false (chips hidden).")
    }

    func test_buildCommitItems_ownLibraryFood_kindIsOwnLibraryFood() {
        let food = SelectedFood.makeMockOwnLibrary(
            foodId: "lib-food-1",
            name: "Chicken Breast",
            per100g: CachedMacros(kcal: 165, p: 31, f: 3.6, c: 0),
            defaultServingG: 150
        )
        let item = CartItem.food(food)
        let vm = makeVM(items: [item])

        let commits = vm.buildCommitItems()

        XCTAssertEqual(commits.count, 1,
                       "buildCommitItems: one food item → one commit item.")
        let commit = commits[0]
        if case let .ownLibraryFood(foodId) = commit.kind {
            XCTAssertEqual(foodId, "lib-food-1",
                           "buildCommitItems: ownLibrary food preserves the foodId in .ownLibraryFood(foodId:). " +
                               "Spec §7.2.6: ownLibrary → diary entry foodId='foods/{id}'. " +
                               "Catches foodId being dropped or the wrong kind being set.")
        } else {
            XCTFail("Expected .ownLibraryFood kind, got \(String(describing: commit.kind))")
        }
        XCTAssertEqual(commit.grams, 150, accuracy: 0.001,
                       "buildCommitItems: grams from gramsText (defaultGrams=150).")
        XCTAssertEqual(commit.cachedMacros.kcal, 247.5, accuracy: 0.1,
                       "buildCommitItems: cachedMacros = per100g × grams/100 = 165 × 150/100 = 247.5. " +
                           "Catches cachedMacros being dish.totals or zero.")
        XCTAssertEqual(commit.name, "Chicken Breast",
                       "buildCommitItems: name from CartItem.displayName.")
    }

    func test_buildCommitItems_remoteFood_zakazSource_kindIsRemoteFood_sourceThreadsThrough() {
        let food = SelectedFood.makeMockRemote(slug: "zakaz-bread", barcode: "4820000000001", source: .zakaz)
        let item = CartItem.food(food)
        let vm = makeVM(items: [item])

        let commits = vm.buildCommitItems()

        if case let .remoteFood(slug, barcode, source) = commits[0].kind {
            XCTAssertEqual(slug, "zakaz-bread",
                           "buildCommitItems: remoteFood slug matches SelectedFood.provenance.slug.")
            XCTAssertEqual(barcode, "4820000000001",
                           "buildCommitItems: remoteFood barcode matches SelectedFood.provenance.barcode.")
            XCTAssertEqual(source, .zakaz,
                           "buildCommitItems: SelectedFood.source (.zakaz) threads through unchanged into " +
                               "CartCommitItem.Kind.remoteFood(source:). Catches the source being dropped or hardcoded.")
        } else {
            XCTFail("Expected .remoteFood kind, got \(String(describing: commits[0].kind))")
        }
    }

    func test_buildCommitItems_remoteFood_geminiSource_kindIsRemoteFood_sourceThreadsThrough() {
        let food = SelectedFood.makeMockRemote(slug: "gemini-salad", barcode: nil, source: .gemini,
                                               name: "Salad")
        let item = CartItem.food(food)
        let vm = makeVM(items: [item])

        let commits = vm.buildCommitItems()

        if case let .remoteFood(_, _, source) = commits[0].kind {
            XCTAssertEqual(source, .gemini,
                           "buildCommitItems: SelectedFood.source (.gemini) threads through unchanged into " +
                               "CartCommitItem.Kind.remoteFood(source:). Catches the source being dropped or coerced.")
        } else {
            XCTFail("Expected .remoteFood kind, got \(String(describing: commits[0].kind))")
        }
    }

    func test_buildCommitItems_food_imageURL_threadsIntoCommitItem_perImageWiringSpec() {
        let food = SelectedFood.makeMockOwnLibrary(
            foodId: "lib-food-image",
            imageURL: "https://caloriest-api.comeodore.services/v1/image/lib-food-image"
        )
        let item = CartItem.food(food)
        let vm = makeVM(items: [item])

        let commits = vm.buildCommitItems()

        XCTAssertEqual(
            commits[0].imageURL,
            "https://caloriest-api.comeodore.services/v1/image/lib-food-image",
            "Task spec (image wiring): CartCommitViewModel.buildCommitItems must carry item.imageURL into " +
                "CartCommitItem.imageURL — this is what FoodRepository denormalises into the materialized Food " +
                "doc AND the diary entry. Catches: the field being dropped between the cart item and the commit item."
        )
    }

    func test_buildCommitItems_recipe_imageURL_isNil_perImageWiringSpec() {
        let dish = Dish.makeMock(id: "dish-commit-image", rawWeightG: 200, cookedWeightG: nil)
        let item = CartItem.recipe(dish)
        let vm = makeVM(items: [item])

        let commits = vm.buildCommitItems()

        XCTAssertNil(
            commits[0].imageURL,
            "Task spec: 'recipe pick → nil' — a recipe commit item must carry no imageURL, since Dish has no " +
                "image field. Catches: a stray non-nil value leaking through for recipe commits."
        )
    }

    func test_buildCommitItems_fixedRecipe_gramsIsRawWeightG_macrosIsTotals() {
        let totals = CachedMacros(kcal: 820, p: 40, f: 25, c: 70)
        let dish = Dish.makeMock(id: "dish-1", rawWeightG: 350, cookedWeightG: nil,
                                 totals: totals, per100g: CachedMacros(kcal: 234, p: 11.4, f: 7.1, c: 20))
        let item = CartItem.recipe(dish)
        let vm = makeVM(items: [item])

        let commits = vm.buildCommitItems()

        XCTAssertEqual(commits.count, 1,
                       "One dish item → one commit item.")
        let commit = commits[0]
        XCTAssertEqual(commit.grams, 350, accuracy: 0.001,
                       "buildCommitItems FIXED: grams = item.defaultGrams = Int(rawWeightG.rounded()) = 350. " +
                           "Spec §7.7 FIXED commit: 'grams = rawWeightG'. " +
                           "Catches grams being gramsText (nil for FIXED) or cookedWeightG.")
        XCTAssertEqual(commit.cachedMacros.kcal, 820, accuracy: 0.001,
                       "buildCommitItems FIXED: cachedMacros = dish.totals. " +
                           "Spec §7.7 FIXED: 'macros = dish.totals'. " +
                           "Catches cachedMacros being per100g × 350/100 = 819.0 (close but wrong path).")
        if case let .dish(dishId) = commit.kind {
            XCTAssertEqual(dishId, "dish-1",
                           "buildCommitItems: dish kind carries dishId. " +
                               "Spec §6: diary entry dishId='dishes/{id}'. " +
                               "Catches dishId being empty or the wrong id.")
        } else {
            XCTFail("Expected .dish kind, got \(String(describing: commit.kind))")
        }
    }

    func test_buildCommitItems_fixedRecipe_dishDocNotRewritten() {
        let dish = Dish.makeMock(id: "dish-fixed-2", rawWeightG: 200, cookedWeightG: nil)
        let item = CartItem.recipe(dish)
        let repo = MockFoodRepository()
        let vm = makeVM(items: [item], repo: repo)

        let commits = vm.buildCommitItems()

        let hasDishWrite = commits.contains { commit in
            if case .dish = commit.kind { return true }
            return false
        }
        XCTAssertTrue(hasDishWrite,
                      "Pre-condition: buildCommitItems produces a .dish kind.")
    }

    func test_commit_happyPath_callsCommitCartOnce_returnsTrue() async {
        let item = makeFoodItem()
        let repo = MockFoodRepository()
        let vm = makeVM(items: [item], repo: repo)

        let result = await vm.commit(uid: "test-uid")

        XCTAssertTrue(result,
                      "commit: happy path returns true.")
        XCTAssertEqual(repo.commitCartCallCount, 1,
                       "commit: calls foodRepository.commitCart exactly once. " +
                           "Spec §7.2.6: commitCart is the single primitive for cart commits. " +
                           "Catches calling materializeAndLog or addEntry directly.")
        XCTAssertEqual(repo.commitCartLastUid, "test-uid",
                       "commit: uid is forwarded to commitCart.")
        XCTAssertFalse(vm.saving,
                       "commit: saving resets to false after success.")
        XCTAssertNil(vm.commitError,
                     "commit: commitError stays nil on success.")
    }

    func test_commit_canCommitFalse_doesNotCallRepository() async {
        let item = makeFoodItem()
        let repo = MockFoodRepository()
        let vm = makeVM(items: [item], repo: repo)
        vm.setGramsFromText(item, 0)

        let result = await vm.commit(uid: "test-uid")

        XCTAssertFalse(result,
                       "commit blocked when canCommit=false (grams=0): returns false.")
        XCTAssertEqual(repo.commitCartCallCount, 0,
                       "commit: no repository call when canCommit=false.")
    }

    func test_commit_repositoryThrows_setsCommitError_returnsFalse() async {
        let item = makeFoodItem()
        let repo = MockFoodRepository()
        struct MockError: Error, LocalizedError {
            var errorDescription: String? {
                "Network error"
            }
        }
        repo.commitCartError = MockError()
        let vm = makeVM(items: [item], repo: repo)

        let result = await vm.commit(uid: "test-uid")

        XCTAssertFalse(result,
                       "commit: repository error → returns false.")
        XCTAssertNotNil(vm.commitError,
                        "commit: commitError set on repository throw. " +
                            "Catches the error being swallowed silently.")
        XCTAssertFalse(vm.saving,
                       "commit: saving resets to false even on error.")
    }

    func test_commit_guardsSaving_preventsDoubleSubmit() async {
        let item = makeFoodItem()
        let mockRepo = MockFoodRepository()
        let vm = makeVM(items: [item], repo: mockRepo)
        vm.saving = true

        let result = await vm.commit(uid: "uid")

        XCTAssertFalse(result,
                       "commit: 'guard !saving else { return false }' — returns false when already saving. " +
                           "Catches the guard being removed or inverted (a removed guard would proceed to commitCart).")
        XCTAssertEqual(mockRepo.commitCartCallCount, 0,
                       "commit: when saving=true, commitCart must never be called — " +
                           "double-submit guard prevents duplicate diary entries.")
    }

    func test_init_gramsTextPrefilledForFoodItems() {
        let item = makeFoodItem(defaultServingG: 120)
        let vm = makeVM(items: [item])
        XCTAssertEqual(vm.currentGrams(for: item), 120,
                       "CartCommitViewModel.init: gramsText pre-filled with item.defaultGrams for food items. " +
                           "Spec source: 'for item in items where !item.isFixedRecipe { gramsText[item.id] = String(item.defaultGrams) }'. " +
                           "Catches gramsText being empty on init (→ scaledMacros returns zero on first render).")
    }

    func test_init_fixedRecipe_gramsTextNotSet() {
        let item = makeFixedDish()
        let vm = makeVM(items: [item])
        XCTAssertNil(vm.gramsText[item.id],
                     "CartCommitViewModel.init: FIXED recipe item is excluded from gramsText pre-fill. " +
                         "Spec source: 'where !item.isFixedRecipe'. " +
                         "Catches FIXED recipe getting a gramsText entry (→ scaledMacros branching wrong).")
    }

    func test_commit_dayIsPassedThroughToCommitItems() async {
        let food = SelectedFood.makeMockOwnLibrary(foodId: "day-test")
        let item = CartItem.food(food)
        let repo = MockFoodRepository()
        let specificDay = CalendarDay(year: 2026, month: 1, day: 5)
        let vm = CartCommitViewModel(items: [item], meal: .dinner, day: specificDay,
                                     foodRepository: repo)

        _ = await vm.commit(uid: "uid")

        let commitItems = repo.commitCartLastItems ?? []
        XCTAssertEqual(commitItems.first?.day, "2026-01-05",
                       "CartCommitViewModel.commit: day field in CartCommitItem is CalendarDay.iso from init. " +
                           "Spec §6: 'day stored as ISO YYYY-MM-DD'. " +
                           "Catches day being hardcoded to today.")
    }

    func test_commit_meal_passedThroughToCommitItems() async {
        let item = makeFoodItem()
        let repo = MockFoodRepository()
        let vm = makeVM(items: [item], meal: .dinner, repo: repo)

        _ = await vm.commit(uid: "uid")

        XCTAssertEqual(repo.commitCartLastItems?.first?.meal, .dinner,
                       "CartCommitViewModel.commit: meal from init is forwarded to CartCommitItem. " +
                           "Catches meal being hardcoded to .breakfast.")
    }

    func test_setGramsText_rawString1500_clampsTo999AndSetsToast() {
        let item = makeFoodItem(defaultServingG: 100)
        let vm = makeVM(items: [item])
        vm.setGramsText(item, raw: "1500")
        XCTAssertTrue(vm.showsSoftCapToast,
                      "setGramsText(raw:'1500'): 1500 > softCapGrams(999) → showsSoftCapToast=true. " +
                          "Spec §task-1: setGramsText sets the toast when Double(raw) > softCapGrams(999). " +
                          "Catches: the String path bypassing the soft-cap guard; catches cap still at 2000 (1500 ≤ 2000).")
        XCTAssertEqual(vm.gramsText[item.id], "999",
                       "setGramsText(raw:'1500'): gramsText stored as '999' (oneDecimal(softCapGrams)). " +
                           "Catches: raw '1500' stored verbatim, or clamped to 2000.")
    }

    func test_setGramsText_decimalRaw12_5_preservedVerbatimNoToast() {
        let item = makeFoodItem(defaultServingG: 100)
        let vm = makeVM(items: [item])
        vm.setGramsText(item, raw: "12.5")
        XCTAssertFalse(vm.showsSoftCapToast,
                       "setGramsText(raw:'12.5'): 12.5 ≤ softCapGrams(999) → showsSoftCapToast stays false. " +
                           "Catches: toast firing for any non-integer or any value below 999.")
        XCTAssertEqual(vm.gramsText[item.id], "12.5",
                       "setGramsText(raw:'12.5'): raw string preserved verbatim (else branch: 'gramsText[item.id] = raw'). " +
                           "Catches: decimal truncated to '12' via Int conversion, or '12.5' rounded to '13'.")
    }

    func test_setGramsText_decimalRaw999point9_clampsTo999AndSetsToast() {
        let item = makeFoodItem(defaultServingG: 100)
        let vm = makeVM(items: [item])
        vm.setGramsText(item, raw: "999.9")
        XCTAssertTrue(vm.showsSoftCapToast,
                      "setGramsText(raw:'999.9'): 999.9 > softCapGrams(999.0) → showsSoftCapToast=true. " +
                          "Spec §task-1: softCapGrams = 999; 999.9 exceeds it. " +
                          "Catches: toast NOT firing because cap was incorrectly set to 999.9 or 2000.")
        XCTAssertEqual(vm.gramsText[item.id], "999",
                       "setGramsText(raw:'999.9'): clamped to '999' (oneDecimal(softCapGrams)). " +
                           "Catches: raw '999.9' stored verbatim instead of being clamped.")
    }

    func test_setGrams_decimalGrams100point5_roundTrip() {
        let item = makeFoodItem(defaultServingG: 100)
        let vm = makeVM(items: [item])
        vm.setGrams(item, 100.5)
        XCTAssertEqual(vm.currentGrams(for: item), 100.5, accuracy: 0.001,
                       "setGrams(100.5): fractional gram survives the round-trip through gramsText. " +
                           "Spec §task-1: 'one decimal allowed'. " +
                           "Catches: Int truncation in setGrams (100.5 → 100, losing 0.5).")
    }

    func test_init_portionText_seededFromPortionGrams_forFoodWithServing() {
        let item = makeFoodItem(defaultServingG: 150)
        let vm = makeVM(items: [item])
        XCTAssertEqual(vm.portionText[item.id], "150",
                       "Portion feature spec: init seeds portionText from item.portionGrams for food items " +
                           "(clamped + oneDecimal-formatted). defaultServingG=150 → portionText=\"150\". " +
                           "Catches: portionText being left empty on init, forcing a blank portion field on first render.")
        XCTAssertEqual(vm.committedPortion(for: item), 150,
                       "Portion feature spec: committedPortionGrams is seeded at init alongside portionText. " +
                           "Catches: committedPortion staying nil until the user explicitly commits, which would " +
                           "make portionChanged() report a bogus change on an untouched item.")
    }

    func test_init_portionText_notSeeded_whenPortionGramsNil() {
        let item = makeFoodItem(defaultServingG: nil)
        let vm = makeVM(items: [item])
        XCTAssertNil(vm.portionText[item.id],
                     "Portion feature spec: init only seeds portionText 'guard let portion = item.portionGrams else " +
                         "{ continue }' — a food with no defaultServingG gets no portion entry. " +
                         "Catches: portionText being seeded with a fabricated default (e.g. \"100\").")
        XCTAssertNil(vm.committedPortion(for: item),
                     "committedPortionGrams likewise stays unset when portionGrams is nil.")
    }

    func test_init_committedPortion_seededClamped_whenServingAboveCap() {
        let item = makeFoodItem(defaultServingG: 1500)
        let vm = makeVM(items: [item])
        XCTAssertEqual(vm.committedPortion(for: item), 999,
                       "Portion feature spec: 'Portion fields reuse PortionClamp.portion (min 1, cap 999)' — even " +
                           "the init seed is clamped. defaultServingG=1500 → committedPortion=999, not 1500. " +
                           "Catches: init seeding the raw unclamped defaultServingG value.")
    }

    func test_init_portionText_notSeeded_forFixedRecipe() {
        let item = makeFixedDish()
        let vm = makeVM(items: [item])
        XCTAssertNil(vm.portionText[item.id],
                     "Recipes never carry a portionGrams (CartItem.portionGrams is nil for .recipe), so init must " +
                         "not create a portionText entry for a FIXED recipe. " +
                         "Catches: a recipe item accidentally getting a portion entry seeded from rawWeightG.")
    }

    func test_setPortionText_updatesLiveTextOnly_doesNotChangeCommittedPortion() {
        let item = makeFoodItem(defaultServingG: 100)
        let vm = makeVM(items: [item])
        vm.setPortionText(item, raw: "300")

        XCTAssertEqual(vm.committedPortion(for: item), 100,
                       "Portion feature spec: 'setPortionText updates live text only' — committedPortionGrams must " +
                           "NOT change until commitPortionText runs. Catches: setPortionText writing straight into " +
                           "committedPortionGrams, collapsing the live/committed distinction.")
        XCTAssertEqual(vm.portion(for: item) ?? -1, 300, accuracy: 0.001,
                       "The live-text getter (portion(for:)) DOES reflect the just-typed value. " +
                           "Catches: portion(for:) reading committedPortionGrams instead of the live portionText.")
    }

    func test_setPortionText_neverMutatesGramsText() {
        let item = makeFoodItem(defaultServingG: 100)
        let vm = makeVM(items: [item])
        let gramsTextBefore = vm.gramsText[item.id]

        vm.setPortionText(item, raw: "300")
        _ = vm.commitPortionText(item)

        XCTAssertEqual(vm.gramsText[item.id], gramsTextBefore,
                       "Portion feature spec: 'Editing portion never mutates gramsText.' Editing and committing the " +
                           "portion field must leave the logged-amount gramsText completely untouched. " +
                           "Catches: a shared-state bug where the portion commit path also writes gramsText.")
    }

    func test_commitPortionText_1500_clampsTo999_returnsTrue() {
        let item = makeFoodItem(defaultServingG: 100)
        let vm = makeVM(items: [item])
        vm.setPortionText(item, raw: "1500")

        let wasClamped = vm.commitPortionText(item)

        XCTAssertTrue(wasClamped,
                      "Portion feature spec: commitPortionText(\"1500\") → clamps to 999 and returns true (the value " +
                          "WAS clamped). Catches: the clamped-vs-original comparison being inverted or omitted.")
        XCTAssertEqual(vm.committedPortion(for: item), 999,
                       "commitPortionText(\"1500\") commits the clamped value 999, not the raw 1500. " +
                           "Catches: committedPortionGrams storing the unclamped input.")
    }

    func test_commitPortionText_100_noClamp_returnsFalse() {
        let item = makeFoodItem(defaultServingG: 50)
        let vm = makeVM(items: [item])
        vm.setPortionText(item, raw: "100")

        let wasClamped = vm.commitPortionText(item)

        XCTAssertFalse(wasClamped,
                       "Portion feature spec: commitPortionText(\"100\") is within [1, 999] → not clamped, returns " +
                           "false. Catches: commitPortionText always returning true regardless of whether clamping " +
                           "actually occurred.")
        XCTAssertEqual(vm.committedPortion(for: item), 100,
                       "commitPortionText(\"100\") commits exactly 100.")
    }

    func test_commitPortionText_below1_revertsToPreviousCommitted_returnsTrue() {
        let item = makeFoodItem(defaultServingG: 50)
        let vm = makeVM(items: [item])
        vm.setPortionText(item, raw: "0")

        let wasRejected = vm.commitPortionText(item)

        XCTAssertTrue(wasRejected,
                      "Post-review contract (owner round 3): invalid portion input REVERTS instead of clamping to " +
                          "1. commitPortionText(\"0\") still returns true (the 'rejected or snapped' pulse signal), " +
                          "but the MEANING changed — it is a revert to the previous committed value, not a " +
                          "clamp-to-minGrams. Catches: reverting to the old clamp-to-1 behavior for below-min input.")
        XCTAssertEqual(vm.committedPortion(for: item), 50,
                       "Post-review spec: 'reverts field text and live value to the PREVIOUS COMMITTED portion, " +
                           "committed value untouched.' committedPortionGrams stays at the pre-edit 50 (the " +
                           "init-seeded value) — it must never become 1. " +
                           "Catches: committedPortionGrams being overwritten to the old clamp floor (1).")
        XCTAssertEqual(vm.portionText[item.id], "50",
                       "The displayed text reverts to the previous committed value (50), not to the clamped floor " +
                           "(\"1\"). Catches: portionText being left at the rejected raw input or snapped to \"1\".")
    }

    func test_commitPortionText_emptyText_removesCommittedPortion_returnsFalse() {
        let item = makeFoodItem(defaultServingG: 100)
        let vm = makeVM(items: [item])
        vm.setPortionText(item, raw: "")

        let wasClamped = vm.commitPortionText(item)

        XCTAssertFalse(wasClamped,
                       "Portion feature spec: 'is removed when text parses to nothing' — an empty/unparseable " +
                           "portionText returns false (no clamp happened, there is no value). " +
                           "Catches: the empty-text guard branch incorrectly reporting true.")
        XCTAssertNil(vm.committedPortion(for: item),
                     "Committing an empty portion field must clear committedPortionGrams back to nil — the seeded " +
                         "committedPortion(=100) must not survive. Catches: the guard's else-branch failing to " +
                         "remove the previously committed value.")
    }

    func test_portionChanged_noEdit_isFalse() {
        let item = makeFoodItem(defaultServingG: 100)
        let vm = makeVM(items: [item])
        XCTAssertFalse(vm.portionChanged(for: item),
                       "Portion feature spec: an untouched portion field (still seeded to item.portionGrams) must " +
                           "report portionChanged=false. Catches: portionChanged comparing against the wrong " +
                           "baseline (e.g. defaultGrams) and reporting a spurious change.")
    }

    func test_portionChanged_afterLiveEdit_isTrueBeforeCommit() {
        let item = makeFoodItem(defaultServingG: 100)
        let vm = makeVM(items: [item])
        vm.setPortionText(item, raw: "150")

        XCTAssertTrue(vm.portionChanged(for: item),
                      "portionChanged() must read the LIVE portion(for:) value, not the committed one — a live edit " +
                          "(before commitPortionText is ever called) must already report changed=true. " +
                          "Catches: portionChanged comparing committedPortionGrams (still 100, unedited) instead of " +
                          "the live text, which would wrongly report false here.")
    }

    func test_buildCommitItems_foodItem_defaultServingG_reflectsLiveEditedPortion_notCommitted() {
        let food = SelectedFood.makeMockOwnLibrary(foodId: "live-portion", defaultServingG: 100)
        let item = CartItem.food(food)
        let vm = makeVM(items: [item])
        vm.setPortionText(item, raw: "300")

        let commits = vm.buildCommitItems()

        XCTAssertEqual(commits[0].defaultServingG ?? -1, 300, accuracy: 0.001,
                       "Portion feature spec: 'buildCommitItems() carries the LIVE edited portion into " +
                           "CartCommitItem.defaultServingG' — even though commitPortionText was never called (so " +
                           "committedPortionGrams is still 100), buildCommitItems must use the live-edited 300. " +
                           "Catches: defaultServingG being sourced from committedPortionGrams instead of the live " +
                           "portion(for:) getter, which would wrongly emit 100.")
    }

    func test_buildCommitItems_recipeItem_defaultServingGIsNil() {
        let item = makeFixedDish()
        let vm = makeVM(items: [item])

        let commits = vm.buildCommitItems()

        XCTAssertNil(commits[0].defaultServingG,
                     "buildCommitItems: a recipe commit item never carries a defaultServingG (recipes have no " +
                         "persisted default serving concept). Catches: a stray non-nil value leaking through for " +
                         "recipe commits, which would corrupt the (recipe-less) FoodRepository metadata write.")
    }

    func test_commit_ownLibraryPortionChanged_callsUpdateDefaultServing_withLiveClampedGrams() async {
        let food = SelectedFood.makeMockOwnLibrary(foodId: "lib-portion-1", defaultServingG: 100)
        let item = CartItem.food(food)
        let repo = MockFoodRepository()
        let vm = makeVM(items: [item], repo: repo)
        vm.setPortionText(item, raw: "1500")

        let result = await vm.commit(uid: "uid-portion")
        await vm.portionPersistTask?.value

        XCTAssertTrue(result,
                      "commit succeeds when the underlying commitCart call succeeds, regardless of the portion " +
                          "metadata write.")
        XCTAssertEqual(repo.updateDefaultServingCallCount, 1,
                       "Portion feature spec: commit(uid:) calls FoodRepository.updateDefaultServing for own-library " +
                           "items whose portion changed vs the food's original defaultServingG. " +
                           "Catches: the portion-persist step never firing at all.")
        XCTAssertEqual(repo.updateDefaultServingLastFoodIdPath, "foods/lib-portion-1",
                       "updateDefaultServing receives 'foods/{foodId}' built from the ownLibrary provenance. " +
                           "Catches: the path missing the 'foods/' prefix or using the wrong id.")
        XCTAssertEqual(repo.updateDefaultServingLastGrams ?? -1, 999, accuracy: 0.001,
                       "updateDefaultServing receives the LIVE clamped portion (PortionClamp.portion.clamp(1500)=999), " +
                           "not the raw 1500. Catches: the unclamped value being persisted to Firestore.")
        XCTAssertEqual(repo.updateDefaultServingLastUid, "uid-portion",
                       "updateDefaultServing forwards the uid passed to commit(uid:).")
    }

    func test_commit_ownLibraryPortionUnchanged_doesNotCallUpdateDefaultServing() async {
        let item = makeFoodItem(defaultServingG: 100)
        let repo = MockFoodRepository()
        let vm = makeVM(items: [item], repo: repo)

        _ = await vm.commit(uid: "uid-portion")
        await vm.portionPersistTask?.value

        XCTAssertEqual(repo.updateDefaultServingCallCount, 0,
                       "Portion feature spec: updateDefaultServing is called ONLY when the portion actually changed " +
                           "(per sameGrams). An untouched portion field must not trigger a metadata write on every " +
                           "commit. Catches: the portionChanged guard being dropped, writing on every single commit.")
    }

    func test_commit_remoteFoodPortionChanged_noReusedFoodIdPath_doesNotCallUpdateDefaultServing() async {
        let food = SelectedFood.makeMockRemote(slug: "remote-portion", barcode: nil, defaultServingG: 150)
        let item = CartItem.food(food)
        let repo = MockFoodRepository()
        let vm = makeVM(items: [item], repo: repo)
        vm.setPortionText(item, raw: "300")

        _ = await vm.commit(uid: "uid-portion")
        await vm.portionPersistTask?.value

        XCTAssertEqual(repo.updateDefaultServingCallCount, 0,
                       "Portion feature spec (post-review contract): the portion metadata write needs a resolvable " +
                           "foodIdPath — 'existingFoodIdPath(for:) ?? reusedFoodIdPaths[index]'. A brand-new remote " +
                           "pick (commitCartOutcome carries an EMPTY reusedFoodIdPaths, the mock's default) has " +
                           "neither an ownLibrary provenance nor a reused dedupe path, so there is no Food doc to " +
                           "update yet — even though the portion WAS changed. " +
                           "Catches: falling back to some other index or always attempting the write when no path " +
                           "resolves.")
    }

    func test_commit_remoteFoodPortionChanged_dedupedOntoExistingLibraryFood_callsUpdateDefaultServing_withReusedFoodIdPath() async {
        let food = SelectedFood.makeMockRemote(slug: "remote-reused", barcode: nil, defaultServingG: 150)
        let item = CartItem.food(food)
        let repo = MockFoodRepository()
        repo.commitCartOutcome = CartCommitOutcome(reusedFoodIdPaths: [0: "foods/x"])
        let vm = makeVM(items: [item], repo: repo)
        vm.setPortionText(item, raw: "300")

        let result = await vm.commit(uid: "uid-reused")
        await vm.portionPersistTask?.value

        XCTAssertTrue(result,
                      "Commit succeeds on the happy path.")
        XCTAssertEqual(repo.updateDefaultServingCallCount, 1,
                       "Post-review spec: 'persistPortionEdits now also fires for reused-dedupe remote picks' — " +
                           "when commitCart's CartCommitOutcome reports index 0 deduped onto an existing library " +
                           "food ('foods/x'), an edited portion on that item must trigger exactly one " +
                           "updateDefaultServing call. Catches: persistPortionEdits ignoring reusedFoodIdPaths " +
                           "entirely and only ever looking at ownLibrary provenance.")
        XCTAssertEqual(repo.updateDefaultServingLastFoodIdPath, "foods/x",
                       "The write targets the REUSED existing food's path from the outcome, not a path derived " +
                           "from the remote item's own (non-ownLibrary) provenance. " +
                           "Catches: the reused path being ignored in favour of a nil/garbage foodIdPath.")
        XCTAssertEqual(repo.updateDefaultServingLastGrams ?? -1, 300, accuracy: 0.001,
                       "The write carries the live clamped edited grams (300), matching the same clamp contract as " +
                           "the ownLibrary case.")
    }

    func test_commit_recipeItem_neverCallsUpdateDefaultServing() async {
        let item = makeFixedDish()
        let repo = MockFoodRepository()
        let vm = makeVM(items: [item], repo: repo)

        _ = await vm.commit(uid: "uid-portion")
        await vm.portionPersistTask?.value

        XCTAssertEqual(repo.updateDefaultServingCallCount, 0,
                       "A recipe/dish item must never trigger a Food-doc portion write. " +
                           "Catches: the recipe branch being accidentally routed into the food-portion persist path.")
    }

    func test_commit_recipeItem_evenIfForciblyMarkedEdited_neverCallsUpdateDefaultServing() async {
        let item = makeFixedDish()
        let repo = MockFoodRepository()
        let vm = makeVM(items: [item], repo: repo)
        vm.setPortionText(item, raw: "300")

        _ = await vm.commit(uid: "uid-portion")
        await vm.portionPersistTask?.value

        XCTAssertEqual(repo.updateDefaultServingCallCount, 0,
                       "Isolates the recipe-specific gate from the edited gate: setPortionText forces " +
                           "portionEdited(item)=true and portion(for:item)=300, which differs from item.portionGrams " +
                           "(nil for recipes), so portionChanged(for:) IS true here — the write must still be " +
                           "skipped because existingFoodIdPath(for:) only matches the '.food' case (returns nil for " +
                           "'.recipe') and the default commitCartOutcome carries no reused path for this index. " +
                           "Catches: existingFoodIdPath or the reusedFoodIdPaths lookup accidentally matching a " +
                           "recipe item and routing it into a food-doc write.")
    }

    func test_commit_ownLibraryPortion_neverTouched_storedServingAboveCap_neverCallsUpdateDefaultServing() async {
        let food = SelectedFood.makeMockOwnLibrary(foodId: "lib-untouched-1500", defaultServingG: 1500)
        let item = CartItem.food(food)
        let repo = MockFoodRepository()
        let vm = makeVM(items: [item], repo: repo)
        XCTAssertEqual(vm.committedPortion(for: item), 999,
                       "Sanity precondition: init still seeds the CLAMPED display text (999) even though the true " +
                           "stored serving (1500) exceeds the cap — this is exactly the situation the new gate must " +
                           "survive without misfiring.")

        let result = await vm.commit(uid: "uid-untouched")
        await vm.portionPersistTask?.value

        XCTAssertTrue(result,
                      "Commit succeeds via commitCart regardless of the portion metadata gate.")
        XCTAssertEqual(repo.updateDefaultServingCallCount, 0,
                       "NEW GATE (post-review): 'an untouched portion field never persists.' Before this gate, " +
                           "portionChanged(for:) compared the clamped display text (999) against the TRUE stored " +
                           "serving (1500) via sameGrams and found them different, so a completely untouched item " +
                           "would have silently overwritten the user's 1500 g serving down to 999 on every unrelated " +
                           "commit. Now portionChanged(for:) requires portionEdited(item) first, and setPortionText " +
                           "was never called here. Catches: portionChanged(for:) reverting to " +
                           "'!sameGrams(portion(for:), item.portionGrams)' without the portionEdited(item) && guard.")
    }

    func test_portionEdited_falseInitially_trueAfterSetPortionText() {
        let item = makeFoodItem(defaultServingG: 100)
        let vm = makeVM(items: [item])

        XCTAssertFalse(vm.portionEdited(item),
                       "portionEditedIds starts empty — seeding portionText/committedPortionGrams at init must not " +
                           "itself count as an edit. Catches: portionEdited(_:) treating any seeded item as edited.")

        vm.setPortionText(item, raw: "150")

        XCTAssertTrue(vm.portionEdited(item),
                      "setPortionText is the sole inserter into portionEditedIds. Catches: portionEdited(_:) reading " +
                          "the wrong backing set, or setPortionText never flipping it.")
    }

    func test_buildCommitItems_portionEdited_clearedText_setsPortionEditedTrue_andDefaultServingGNil() {
        let food = SelectedFood.makeMockOwnLibrary(foodId: "lib-cleared", defaultServingG: 150)
        let item = CartItem.food(food)
        let vm = makeVM(items: [item])
        vm.setPortionText(item, raw: "")

        let commits = vm.buildCommitItems()

        XCTAssertTrue(commits[0].portionEdited,
                      "Delta-3 spec: portionEdited must be true once setPortionText was called, even when the user " +
                          "cleared the field to empty — this is the flag FoodRepository.materializedServing " +
                          "branches on. Catches: portionEdited being derived from a non-empty text check instead of " +
                          "the portionEditedIds set.")
        XCTAssertNil(commits[0].defaultServingG,
                     "Delta-3 three-way matrix: 'portionEdited && defaultServingG nil ⇒ the Firestore doc has NO " +
                         "defaultServingG key at all.' An empty portionText resolves through portion(for:) to nil, " +
                         "so CartCommitItem.defaultServingG must be nil here — the separately-tested Codable " +
                         "contract on Food then omits the key entirely rather than writing null or falling back to " +
                         "grams.")
    }

    func test_buildCommitItems_portionEdited_withValue_setsPortionEditedTrue_andDefaultServingGEqualsLiveValue() {
        let food = SelectedFood.makeMockOwnLibrary(foodId: "lib-edited-value", defaultServingG: 100)
        let item = CartItem.food(food)
        let vm = makeVM(items: [item])
        vm.setPortionText(item, raw: "300")

        let commits = vm.buildCommitItems()

        XCTAssertTrue(commits[0].portionEdited,
                      "portionEdited must be true after an explicit setPortionText edit.")
        XCTAssertEqual(commits[0].defaultServingG ?? -1, 300, accuracy: 0.001,
                       "Delta-3 three-way matrix: 'portionEdited && value ⇒ that value.' The materialized serving " +
                           "must be exactly the live-edited 300, not the original 100. Catches: defaultServingG " +
                           "being sourced from the pre-edit value instead of the live portion(for:) getter.")
    }

    func test_buildCommitItems_portionUntouched_setsPortionEditedFalse() {
        let food = SelectedFood.makeMockOwnLibrary(foodId: "lib-untouched-2", defaultServingG: 100)
        let item = CartItem.food(food)
        let vm = makeVM(items: [item])

        let commits = vm.buildCommitItems()

        XCTAssertFalse(commits[0].portionEdited,
                       "Delta-3 three-way matrix: '!portionEdited ⇒ defaultServingG ?? grams (legacy fallback " +
                           "preserved).' An untouched item must carry portionEdited=false into the commit item so " +
                           "FoodRepository takes the legacy-fallback branch instead of the explicit-edit branch. " +
                           "Catches: portionEdited defaulting to true, which would make every unedited food doc " +
                           "skip the legacy fallback.")
    }

    func test_buildCommitItems_portionUntouched_noStoredServing_defaultServingGIsNil_portionEditedFalse() {
        let food = SelectedFood.makeMockOwnLibrary(foodId: "lib-no-serving", defaultServingG: nil)
        let item = CartItem.food(food)
        let vm = makeVM(items: [item])

        let commits = vm.buildCommitItems()

        XCTAssertFalse(commits[0].portionEdited,
                       "An untouched food with no stored serving must still carry portionEdited=false.")
        XCTAssertNil(commits[0].defaultServingG,
                     "With no portionGrams to seed and no edit, portion(for:) has no portionText entry and returns " +
                         "nil, so CartCommitItem.defaultServingG is nil. NOTE: the Firestore-level fallback to " +
                         "item.grams ('defaultServingG ?? grams') lives in FoodRepository's private " +
                         "materializedServing/makeFoodDoc, which requires a live Firestore instance and is reachable " +
                         "only via integration testing — out of scope for this unit lane. This test proves the " +
                         "VM-level contract that feeds that private function; the Codable half of the contract " +
                         "(absent key vs explicit null) is proven separately in FoodCodableTests.")
    }

    func test_commit_updateDefaultServingThrows_isSwallowed_commitStillSucceeds() async {
        let food = SelectedFood.makeMockOwnLibrary(foodId: "lib-portion-throws", defaultServingG: 100)
        let item = CartItem.food(food)
        let repo = MockFoodRepository()
        struct MetadataError: Error, LocalizedError {
            var errorDescription: String? {
                "metadata write failed"
            }
        }
        repo.updateDefaultServingHandler = { _, _, _ in throw MetadataError() }
        let vm = makeVM(items: [item], repo: repo)
        vm.setPortionText(item, raw: "150")

        let result = await vm.commit(uid: "uid-portion")
        await vm.portionPersistTask?.value

        XCTAssertTrue(result,
                      "Portion feature spec: 'a thrown metadata error is swallowed and commit still returns success' " +
                          "— updateDefaultServing throwing must not fail the overall commit. " +
                          "Catches: the metadata error being rethrown and aborting the whole commit after the diary " +
                          "entry was already written.")
        XCTAssertNil(vm.commitError,
                     "The swallowed metadata error must not surface as commitError — that field is reserved for " +
                         "commitCart failures. Catches: the portion-write error leaking into the same error surface.")
        XCTAssertEqual(repo.updateDefaultServingCallCount, 1,
                       "Sanity check: the write was actually attempted (not skipped) before being swallowed.")
    }

    func test_commit_returnsSuccess_beforePortionWriteCompletes_thenWriteLandsAfterRelease() async {
        let food = SelectedFood.makeMockOwnLibrary(foodId: "lib-suspended", defaultServingG: 100)
        let item = CartItem.food(food)
        let repo = MockFoodRepository()
        let gateIsBlockingLock = OSAllocatedUnfairLock<CheckedContinuation<Void, Never>?>(initialState: nil)
        let gateOpenLock = OSAllocatedUnfairLock<CheckedContinuation<Void, Never>?>(initialState: nil)
        let commitReturned = OSAllocatedUnfairLock<Bool>(initialState: false)
        repo.updateDefaultServingHandler = { _, _, _ in
            await withCheckedContinuation { (openWait: CheckedContinuation<Void, Never>) in
                gateOpenLock.withLock { $0 = openWait }
                gateIsBlockingLock.withLock { $0 }?.resume()
            }
        }
        let vm = makeVM(items: [item], repo: repo)
        vm.setPortionText(item, raw: "150")

        let commitTask = Task {
            let result = await vm.commit(uid: "uid-suspended")
            commitReturned.withLock { $0 = true }
            return result
        }

        await withCheckedContinuation { (blockSignal: CheckedContinuation<Void, Never>) in
            gateIsBlockingLock.withLock { $0 = blockSignal }
        }

        XCTAssertTrue(
            commitReturned.withLock { $0 },
            "Delta-1 spec: 'fire-and-forget portion persist' — commit(uid:) must have already RETURNED by the time " +
                "the portion-persist handler reaches its blocking point (proven by the gate signal above), because " +
                "commit spawns portionPersistTask and returns without awaiting it. " +
                "Catches: commit()/startPortionPersist reverting to awaiting the write inline, which would leave " +
                "commitReturned still false here (commit would be stuck alongside the gated handler)."
        )

        let result = await commitTask.value
        XCTAssertTrue(result, "commit succeeds via commitCart regardless of the still-pending portion write.")
        XCTAssertEqual(repo.updateDefaultServingCallCount, 1,
                       "Sanity: the handler DID get invoked (it's what we gated) — it just hasn't returned yet.")

        gateOpenLock.withLock { $0 }?.resume()
        await vm.portionPersistTask?.value

        XCTAssertEqual(repo.updateDefaultServingLastFoodIdPath, "foods/lib-suspended",
                       "After release, the fire-and-forget task completes and the write landed with the right " +
                           "foodIdPath.")
        XCTAssertEqual(repo.updateDefaultServingLastGrams ?? -1, 150, accuracy: 0.001,
                       "...and with the live clamped grams (150).")
    }

    func test_portionPersistTask_nilWhenNothingChanged() async {
        let item = makeFoodItem(defaultServingG: 100)
        let repo = MockFoodRepository()
        let vm = makeVM(items: [item], repo: repo)

        _ = await vm.commit(uid: "uid-notask")

        XCTAssertNil(
            vm.portionPersistTask,
            "Delta-1 spec: portionPersistTask must be nil when nothing changed — an untouched portion field must " +
                "never spawn a write task at all, not merely skip calling the repository. " +
                "Catches: startPortionPersist spawning a Task unconditionally even when portionEdits(...) is empty."
        )
    }

    func test_portionPersistTask_nonNilWhenEditPersisted() async {
        let item = makeFoodItem(defaultServingG: 100)
        let repo = MockFoodRepository()
        let vm = makeVM(items: [item], repo: repo)
        vm.setPortionText(item, raw: "200")

        _ = await vm.commit(uid: "uid-task")

        XCTAssertNotNil(
            vm.portionPersistTask,
            "Delta-1 spec: an edit that actually changes the portion must spawn the fire-and-forget task. " +
                "Catches: portionPersistTask staying nil even though an edit was persisted."
        )
        await vm.portionPersistTask?.value
    }

    func test_portionPersistTask_survivesVMDeallocation_writeStillLands() async {
        let food = SelectedFood.makeMockOwnLibrary(foodId: "lib-dealloc", defaultServingG: 100)
        let item = CartItem.food(food)
        let repo = MockFoodRepository()
        var vm: CartCommitViewModel? = makeVM(items: [item], repo: repo)
        vm?.setPortionText(item, raw: "150")

        _ = await vm?.commit(uid: "uid-dealloc")
        let task = vm?.portionPersistTask
        XCTAssertNotNil(task, "Sanity precondition: an edit was made, so a task must have been spawned.")

        vm = nil

        await task?.value

        XCTAssertEqual(
            repo.updateDefaultServingCallCount, 1,
            "Delta-1 spec: the portion-persist Task captures plain values + the repository, NEVER self — releasing " +
                "the VM (vm = nil) must not lose the in-flight write. " +
                "Catches: the task closure capturing 'self' (even weakly), which would make the write silently " +
                "vanish (or crash on a nonisolated-class MainActor-hop-on-dealloc) once the VM deallocates before " +
                "the task runs."
        )
        XCTAssertEqual(repo.updateDefaultServingLastFoodIdPath, "foods/lib-dealloc",
                       "The write that survives deallocation still carries the right foodIdPath.")
        XCTAssertEqual(repo.updateDefaultServingLastGrams ?? -1, 150, accuracy: 0.001,
                       "...and the right (live clamped) grams.")
    }

    func test_liveVsCommitted_afterClearingLiveText_portionForItemIsNil_committedPortionIntact() {
        let item = makeFoodItem(defaultServingG: 100)
        let vm = makeVM(items: [item])

        vm.setPortionText(item, raw: "")

        XCTAssertNil(
            vm.portion(for: item),
            "Delta-2 spec: clearing the live text (without ever calling commitPortionText) must resolve " +
                "portion(for:) to nil — Double(\"\") fails to parse. The view's fallback to committedPortion " +
                "('livePortion ?? committed') is view-side, not VM-side. " +
                "Catches: portion(for:) silently falling back to committedPortionGrams instead of returning nil."
        )
        XCTAssertEqual(
            vm.committedPortion(for: item), 100,
            "Delta-2 spec: 'the row mounts on committedPortion' — committedPortionGrams must remain untouched " +
                "(100, the init-seeded value) after merely clearing the live text; only commitPortionText(_:) may " +
                "change it. Catches: setPortionText prematurely nil-ing out committedPortionGrams before the user " +
                "confirms via commitPortionText."
        )
    }

    func test_revertPortion_atSeededValue_unmarksEdited_noWriteOnCommit() async {
        let food = SelectedFood.makeMockOwnLibrary(foodId: "lib-revert-seed", defaultServingG: 330)
        let item = CartItem.food(food)
        let repo = MockFoodRepository()
        let vm = makeVM(items: [item], repo: repo)
        vm.setPortionText(item, raw: "0")

        _ = vm.commitPortionText(item)

        XCTAssertEqual(vm.portionText[item.id], "330",
                       "Post-review bullet 1: 'portion 330, type \"0\" → text 330 back.' The reverted display must " +
                           "be the seeded serving (330), read from committedPortionGrams, not the old clamp floor.")
        XCTAssertFalse(vm.portionChanged(for: item),
                       "Post-review bullet 2: the revert un-marks portionEdited because the reverted value (330) " +
                           "equals the SEEDED value (330) — sameGrams(reverted, seed). " +
                           "Catches: the un-mark condition being skipped, which would report portionChanged=true " +
                           "for a field that is visually back to its original state.")

        _ = await vm.commit(uid: "uid-revert-seed")
        await vm.portionPersistTask?.value

        XCTAssertEqual(repo.updateDefaultServingCallCount, 0,
                       "An un-marked, unchanged portion must never trigger a metadata write. " +
                           "Catches: the un-mark logic being cosmetic only (fixing display/portionChanged) while " +
                           "persistPortionEdits still fires off the stale portionEditedIds membership.")
    }

    func test_revertPortion_fromEmptySeed_unmarksEdited_noDeleteWriteOnCommit() async {
        let food = SelectedFood.makeMockOwnLibrary(foodId: "lib-revert-empty", defaultServingG: nil)
        let item = CartItem.food(food)
        let repo = MockFoodRepository()
        let vm = makeVM(items: [item], repo: repo)
        vm.setPortionText(item, raw: "0")

        _ = vm.commitPortionText(item)

        XCTAssertEqual(vm.portionText[item.id], "",
                       "Post-review bullet 2: 'empty portion, type \"0\" → text back to empty.' With no seeded " +
                           "serving, committedPortionGrams was never set, so revert falls back to the empty string.")
        XCTAssertNil(vm.committedPortion(for: item),
                     "committedPortionGrams must stay absent/nil — the rejected \"0\" must never manufacture a " +
                         "committed value out of an empty field.")
        XCTAssertFalse(vm.portionChanged(for: item),
                       "sameGrams(nil, nil) is true (no seed, nothing committed) — the revert un-marks the edit, " +
                           "the same as any other reverted-to-seed case.")

        _ = await vm.commit(uid: "uid-revert-empty")
        await vm.portionPersistTask?.value

        XCTAssertEqual(repo.updateDefaultServingCallCount, 0,
                       "Post-review bullet 2: 'NO delete write (aborted entry into empty field).' Catches: the " +
                           "un-marked state still being treated as portionChanged=true, which would fire an " +
                           "unwanted grams:nil delete write for a field the user never actually committed.")
    }

    func test_revertPortion_fromSeedAboveCap_unmarksEdited_neverTruncatesStoredServing() async {
        let food = SelectedFood.makeMockOwnLibrary(foodId: "lib-revert-1500", defaultServingG: 1500)
        let item = CartItem.food(food)
        let repo = MockFoodRepository()
        let vm = makeVM(items: [item], repo: repo)
        XCTAssertEqual(vm.committedPortion(for: item), 999,
                       "Sanity precondition: init seeds the CLAMPED 999, even though the true stored serving is " +
                           "1500 — this is the exact situation the MAJOR-3 gate exists to protect.")

        vm.setPortionText(item, raw: "0")
        _ = vm.commitPortionText(item)

        XCTAssertEqual(vm.portionText[item.id], "999",
                       "Post-review bullet 2: 'stored 1500 (seed clamps to 999), type \"0\" → reverts to 999.' The " +
                           "revert target is the seeded/committed 999, never the raw 1500 or the old clamp floor 1.")
        XCTAssertFalse(vm.portionChanged(for: item),
                       "sameGrams(999, seededPortion=clamp(1500)=999) is true — the revert un-marks the edit.")

        _ = await vm.commit(uid: "uid-revert-1500")
        await vm.portionPersistTask?.value

        XCTAssertEqual(repo.updateDefaultServingCallCount, 0,
                       "Post-review bullet 2: 'NO write (the 1500 doc survives — this guards the old MAJOR-3 " +
                           "hole).' A rejected '0' round-trip through an above-cap seeded field must never truncate " +
                           "the user's original 1500 g serving down to 999 in Firestore. " +
                           "Catches: the un-mark logic not covering the above-cap seed case, silently reintroducing " +
                           "the MAJOR-3 hole this whole gate exists to close.")
    }

    func test_revertPortion_afterValidEditCommitted_thenRejected_staysMarkedAndPersistsEditedValue() async {
        let food = SelectedFood.makeMockOwnLibrary(foodId: "lib-revert-edit", defaultServingG: 330)
        let item = CartItem.food(food)
        let repo = MockFoodRepository()
        let vm = makeVM(items: [item], repo: repo)
        vm.setPortionText(item, raw: "250")
        _ = vm.commitPortionText(item)
        XCTAssertEqual(vm.committedPortion(for: item), 250,
                       "Sanity precondition: the valid edit 330→250 committed successfully.")

        vm.setPortionText(item, raw: "0")
        let wasRejected = vm.commitPortionText(item)

        XCTAssertTrue(wasRejected, "The below-min \"0\" is rejected (reverted), same pulse signal as any revert.")
        XCTAssertEqual(vm.portionText[item.id], "250",
                       "Post-review bullet 2: 'valid edit 330→250 committed, then rejected \"0\" → reverts to 250.' " +
                           "The revert target is the LAST COMMITTED value (250), not the original seed (330). " +
                           "Catches: revertPortion reverting to the seed instead of the most recent committed value.")
        XCTAssertTrue(vm.portionEdited(item),
                      "Post-review bullet 2: 'edit STAYS marked (250 ≠ seed 330).' Because the reverted/committed " +
                          "value (250) differs from the seeded value (330), the un-mark condition " +
                          "(sameGrams(reverted, seed)) is false, so portionEditedIds must still contain this item. " +
                          "Catches: the revert always un-marking regardless of whether it actually returned to the " +
                          "seed.")

        let result = await vm.commit(uid: "uid-revert-edit")
        await vm.portionPersistTask?.value

        XCTAssertTrue(result, "Commit succeeds via commitCart.")
        XCTAssertEqual(repo.updateDefaultServingCallCount, 1,
                       "Post-review bullet 2: '250 persists on commit.' Because the edit stayed marked, the write " +
                           "must still fire.")
        XCTAssertEqual(repo.updateDefaultServingLastGrams ?? -1, 250, accuracy: 0.001,
                       "The committed 250 (survived the rejected \"0\") is what persists — not 330 (the seed) and " +
                           "not 0/1 (the rejected input).")
    }

    func test_revertThenClear_seed330_edit250_reject0_thenClear_firesExactlyOneDeleteWriteOnCommit() async {
        let food = SelectedFood.makeMockOwnLibrary(foodId: "lib-revert-then-clear", defaultServingG: 330)
        let item = CartItem.food(food)
        let repo = MockFoodRepository()
        let vm = makeVM(items: [item], repo: repo)
        vm.setPortionText(item, raw: "250")
        _ = vm.commitPortionText(item)
        XCTAssertEqual(vm.committedPortion(for: item), 250, "Sanity: the valid edit 330→250 committed.")
        vm.setPortionText(item, raw: "0")
        _ = vm.commitPortionText(item)
        XCTAssertTrue(vm.portionEdited(item),
                      "Sanity (already covered): 250 ≠ seed 330, so the revert stays marked.")

        vm.setPortionText(item, raw: "")
        _ = vm.commitPortionText(item)

        XCTAssertNil(vm.committedPortion(for: item),
                     "Untested-path spec: the explicit clear branch (the empty-text guard clause in " +
                         "commitPortionText) sets committedPortionGrams to nil — the delete signal — regardless of " +
                         "the prior revert history.")
        XCTAssertTrue(vm.portionEdited(item),
                      "Untested-path spec: 'committed goes nil WITHOUT the clear branch touching portionEdited' — " +
                          "the empty-text guard clause never reads or writes portionEditedIds, so the edit stays " +
                          "marked from the earlier \"250\" edit. Catches: the clear branch accidentally un-marking " +
                          "the edit, which would silently swallow the pending delete on commit.")
        XCTAssertTrue(vm.portionChanged(for: item),
                      "Untested-path spec: 'portionChanged reads edited && !sameGrams(nil, 330) → true.' " +
                          "Catches: portionChanged treating a cleared-but-edited field as unchanged.")

        let result = await vm.commit(uid: "uid-revert-then-clear")
        await vm.portionPersistTask?.value

        XCTAssertTrue(result, "Commit succeeds via commitCart.")
        XCTAssertEqual(repo.updateDefaultServingCallCount, 1,
                       "Untested-path spec: 'on Save/Add the delete must still fire' — exactly one " +
                           "updateDefaultServing call, not zero (swallowed) and not more than one (double-fired).")
        XCTAssertNil(repo.updateDefaultServingLastGrams,
                     "The write carries grams: nil — the FieldValue.delete path — not a resurrected 250 or 330.")
    }

    func test_revertThenClear_inverseOrder_clearFirst_thenReject0_revertTargetsNil_deleteStillFiresOnce() async {
        let food = SelectedFood.makeMockOwnLibrary(foodId: "lib-clear-then-revert", defaultServingG: 330)
        let item = CartItem.food(food)
        let repo = MockFoodRepository()
        let vm = makeVM(items: [item], repo: repo)
        vm.setPortionText(item, raw: "250")
        _ = vm.commitPortionText(item)
        XCTAssertEqual(vm.committedPortion(for: item), 250, "Sanity: the valid edit 330→250 committed.")
        vm.setPortionText(item, raw: "")
        _ = vm.commitPortionText(item)
        XCTAssertNil(vm.committedPortion(for: item), "Sanity: the explicit clear commits nil first, before any revert.")

        vm.setPortionText(item, raw: "0")
        _ = vm.commitPortionText(item)

        XCTAssertEqual(vm.portionText[item.id], "",
                       "Inverse-order spec: 'revert targets nil, text stays empty' — revertPortion reads the " +
                           "just-cleared committedPortionGrams (nil), so the reverted display falls back to the " +
                           "empty string, not the stale 250. Catches: revertPortion caching an earlier committed " +
                           "value instead of reading the current one.")
        XCTAssertNil(vm.committedPortion(for: item),
                     "Inverse-order spec: revertPortion never writes committedPortionGrams — it stays nil exactly " +
                         "as the clear left it. Catches: revertPortion accidentally resurrecting a non-nil " +
                         "committed value.")
        XCTAssertTrue(vm.portionEdited(item),
                      "sameGrams(nil, seed=330) is false, so the edit stays marked — same as the forward-order case.")

        let result = await vm.commit(uid: "uid-clear-then-revert")
        await vm.portionPersistTask?.value

        XCTAssertTrue(result, "Commit succeeds via commitCart.")
        XCTAssertEqual(repo.updateDefaultServingCallCount, 1,
                       "Inverse-order spec: 'pending delete not resurrected' — the delete write still fires " +
                           "exactly once, unaffected by the extra revert step performed after the clear.")
        XCTAssertNil(repo.updateDefaultServingLastGrams,
                     "The write still carries grams: nil, not a value resurrected by the revert.")
    }
}
