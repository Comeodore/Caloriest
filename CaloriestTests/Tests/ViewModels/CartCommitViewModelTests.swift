import XCTest
@testable import Caloriest

@MainActor
final class CartCommitViewModelTests: BaseTestCase {

    private let defaultDay = CalendarDay(year: 2026, month: 6, day: 14)

    private func makeFoodItem(
        foodId: String = "food-1",
        kcal: Double = 200,
        defaultServingG: Double? = 100
    ) -> CartItem {
        let food = SelectedFood(
            name: "Test Food",
            brand: nil,
            per100g: CachedMacros(kcal: kcal, p: 10, f: 5, c: 30),
            defaultServingG: defaultServingG,
            lastLoggedGrams: nil,
            imageURL: nil,
            isLiquid: false,
            source: .userCreated,
            provenance: .ownLibrary(foodId: foodId)
        )
        return .food(food)
    }

    private func makeFixedDish(totals: CachedMacros = CachedMacros(kcal: 600, p: 30, f: 20, c: 60)) -> CartItem {
        let dish = Dish.makeMock(id: "dish-fixed", rawWeightG: 300, cookedWeightG: nil,
                                 totals: totals, per100g: CachedMacros(kcal: 200, p: 10, f: 6, c: 20))
        return .recipe(dish)
    }

    private func makeVM(items: [CartItem], repo: MockFoodRepository = MockFoodRepository()) -> CartCommitViewModel {
        CartCommitViewModel(items: items, meal: .breakfast, day: defaultDay, foodRepository: repo)
    }

    func test_totalKcal_addsTheProductByItsAmountAndTheWholeRecipe() {
        let food = makeFoodItem(foodId: "f1", kcal: 200, defaultServingG: 100)
        let dish = makeFixedDish(totals: CachedMacros(kcal: 500, p: 25, f: 15, c: 50))
        let vm = makeVM(items: [food, dish])

        XCTAssertEqual(vm.totalKcal, 700, accuracy: 0.001,
                       "totalKcal: food(200×1.0=200) + FIXED dish(totals.kcal=500) = 700. " +
                           "Catches FIXED dish being double-scaled.")
    }

    func test_oneGram_isEnough() {
        let item = makeFoodItem(defaultServingG: 100)
        let vm = makeVM(items: [item])
        vm.setGramsFromText(item, 1)
        XCTAssertTrue(vm.isValid(item),
                      "isValid at minGrams=1 boundary: grams >= 1 && grams <= 99999 → true. " +
                          "Catches off-by-one where minGrams guard uses > instead of >=.")
    }

    func test_severalProducts_onlyTheEmptyOneIsMarked_andBlocksTheButton() {
        let milk = CartItem.food(.makeMockOwnLibrary(foodId: "f1", name: "Milk"))
        let bread = CartItem.food(.makeMockOwnLibrary(foodId: "f2", name: "Rye bread"))
        let vm = makeVM(items: [milk, bread])
        vm.setGramsText(bread, raw: "")
        XCTAssertTrue(vm.isValid(milk))
        XCTAssertFalse(vm.isValid(bread))
        XCTAssertEqual(vm.problem, "Enter all amounts")
        XCTAssertFalse(vm.canCommit)
        vm.setGramsText(bread, raw: "40")
        XCTAssertNil(vm.problem)
        XCTAssertTrue(vm.canCommit)
    }

    func test_packSize_goesWithTheProduct() {
        var food = SelectedFood.makeMockOwnLibrary(foodId: "f1")
        food.packageG = 350
        XCTAssertEqual(makeVM(items: [.food(food)]).buildCommitItems().first?.packageG, 350)
    }

    func test_estimate_isSavedAsAnEstimate() {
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

    func test_picture_goesWithTheProduct() {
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
            "CartCommitViewModel.buildCommitItems must carry item.imageURL into CartCommitItem.imageURL — this is " +
                "what FoodRepository denormalises into the materialized Food doc AND the diary entry. Catches: the " +
                "field being dropped between the cart item and the commit item."
        )
    }

    func test_zeroAmount_isNeverSaved() async {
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

    func test_failedAdd_isShown_andCanBeTriedAgain() async {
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

    func test_secondTap_afterTheAdd_doesNotLogTwice() async {
        let repo = MockFoodRepository()
        let vm = makeVM(items: [makeFixedDish()], repo: repo)

        let first = await vm.commit(uid: "uid")
        let second = await vm.commit(uid: "uid")

        XCTAssertTrue(first)
        XCTAssertFalse(second, "The screen is still closing after the first tap")
        XCTAssertEqual(repo.commitCartCallCount, 1)
    }

    func test_lastAmountOfTwoAndAHalfGrams_comesBackUnrounded() {
        let item = CartItem.food(.makeMockOwnLibrary(defaultServingG: nil, lastLoggedGrams: 2.5))
        let vm = makeVM(items: [item])

        XCTAssertEqual(vm.gramsText[item.id], "2.5")
        XCTAssertEqual(vm.buildCommitItems().first?.grams, 2.5)
    }

    func test_editedServing_leavesTheAmountAlone() {
        let item = makeFoodItem(defaultServingG: 100)
        let vm = makeVM(items: [item])
        let gramsTextBefore = vm.gramsText[item.id]

        vm.setPortionText(item, raw: "300")
        _ = vm.commitPortionText(item)

        XCTAssertEqual(vm.gramsText[item.id], gramsTextBefore,
                       "Editing the portion never mutates gramsText: editing and committing the portion field must " +
                           "leave the logged-amount gramsText completely untouched. Catches: a shared-state bug " +
                           "where the portion commit path also writes gramsText.")
    }

    func test_servingOfAShopProductThatIsAlreadyInTheLibrary_isSavedOnThatProduct() async {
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
                       "persistPortionEdits also fires for reused-dedupe remote picks — when commitCart's " +
                           "CartCommitOutcome reports index 0 deduped onto an existing library food ('foods/x'), an " +
                           "edited portion on that item must trigger exactly one updateDefaultServing call. Catches: " +
                           "persistPortionEdits ignoring reusedFoodIdPaths entirely and only ever looking at " +
                           "ownLibrary provenance.")
        XCTAssertEqual(repo.updateDefaultServingLastFoodIdPath, "foods/x",
                       "The write targets the REUSED existing food's path from the outcome, not a path derived " +
                           "from the remote item's own (non-ownLibrary) provenance. " +
                           "Catches: the reused path being ignored in favour of a nil/garbage foodIdPath.")
        XCTAssertEqual(repo.updateDefaultServingLastGrams ?? -1, 300, accuracy: 0.001,
                       "The write carries the live clamped edited grams (300), matching the same clamp contract as " +
                           "the ownLibrary case.")
    }

    func test_editedServing_goesWithTheProduct() {
        let food = SelectedFood.makeMockOwnLibrary(foodId: "lib-edited-value", defaultServingG: 100)
        let item = CartItem.food(food)
        let vm = makeVM(items: [item])
        vm.setPortionText(item, raw: "300")

        let commits = vm.buildCommitItems()

        XCTAssertEqual(commits[0].defaultServingG ?? -1, 300, accuracy: 0.001,
                       "portionEdited && value ⇒ that value. The materialized serving must be exactly the " +
                           "live-edited 300, not the original 100. Catches: defaultServingG being sourced from the " +
                           "pre-edit value instead of the live portion(for:) getter.")
    }

    func test_servingThatCouldNotBeSaved_doesNotFailTheAdd() async {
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
                      "A thrown metadata error is swallowed and commit still returns success — updateDefaultServing " +
                          "throwing must not fail the overall commit. Catches: the metadata error being rethrown and " +
                          "aborting the whole commit after the diary entry was already written.")
        XCTAssertNil(vm.commitError,
                     "The swallowed metadata error must not surface as commitError — that field is reserved for " +
                         "commitCart failures. Catches: the portion-write error leaking into the same error surface.")
        XCTAssertEqual(repo.updateDefaultServingCallCount, 1,
                       "Sanity check: the write was actually attempted (not skipped) before being swallowed.")
    }

    func test_editedServing_isSavedAlsoWhenTheScreenIsGone() async {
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
            "The portion-persist Task captures plain values + the repository, NEVER self — releasing the VM (vm = " +
                "nil) must not lose the in-flight write. Catches: the task closure capturing 'self' (even weakly), " +
                "which would make the write silently vanish (or crash on a nonisolated-class " +
                "MainActor-hop-on-dealloc) once the VM deallocates before the task runs."
        )
        XCTAssertEqual(repo.updateDefaultServingLastFoodIdPath, "foods/lib-dealloc",
                       "The write that survives deallocation still carries the right foodIdPath.")
        XCTAssertEqual(repo.updateDefaultServingLastGrams ?? -1, 150, accuracy: 0.001,
                       "...and the right (live clamped) grams.")
    }

    func test_zeroServing_bringsTheOldOneBack_andWritesNothing() async {
        let food = SelectedFood.makeMockOwnLibrary(foodId: "lib-revert-seed", defaultServingG: 330)
        let item = CartItem.food(food)
        let repo = MockFoodRepository()
        let vm = makeVM(items: [item], repo: repo)
        vm.setPortionText(item, raw: "0")

        _ = vm.commitPortionText(item)

        XCTAssertEqual(vm.portionText[item.id], "330",
                       "Portion 330, type \"0\" → text 330 back. The reverted display must be the seeded serving " +
                           "(330), read from committedPortionGrams, not the old clamp floor.")
        XCTAssertFalse(vm.portionChanged(for: item),
                       "The revert un-marks portionEdited because the reverted value (330) equals the SEEDED value " +
                           "(330) — sameGrams(reverted, seed). Catches: the un-mark condition being skipped, which " +
                           "would report portionChanged=true for a field that is visually back to its original state.")

        _ = await vm.commit(uid: "uid-revert-seed")
        await vm.portionPersistTask?.value

        XCTAssertEqual(repo.updateDefaultServingCallCount, 0,
                       "An un-marked, unchanged portion must never trigger a metadata write. " +
                           "Catches: the un-mark logic being cosmetic only (fixing display/portionChanged) while " +
                           "persistPortionEdits still fires off the stale portionEditedIds membership.")
    }

    func test_clearedServing_isRemovedFromTheProduct_alsoAfterOtherEdits() async {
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
                     "The explicit clear branch (the empty-text guard clause in commitPortionText) sets " +
                         "committedPortionGrams to nil — the delete signal — regardless of the prior revert history.")
        XCTAssertTrue(vm.portionEdited(item),
                      "The committed portion goes nil WITHOUT the clear branch touching portionEdited — the " +
                          "empty-text guard clause never reads or writes portionEditedIds, so the edit stays marked " +
                          "from the earlier \"250\" edit. Catches: the clear branch accidentally un-marking the " +
                          "edit, which would silently swallow the pending delete on commit.")
        XCTAssertTrue(vm.portionChanged(for: item),
                      "portionChanged reads edited && !sameGrams(nil, 330) → true. Catches: portionChanged treating " +
                          "a cleared-but-edited field as unchanged.")

        let result = await vm.commit(uid: "uid-revert-then-clear")
        await vm.portionPersistTask?.value

        XCTAssertTrue(result, "Commit succeeds via commitCart.")
        XCTAssertEqual(repo.updateDefaultServingCallCount, 1,
                       "On Save/Add the delete must still fire — exactly one updateDefaultServing call, not zero " +
                           "(swallowed) and not more than one (double-fired).")
        XCTAssertNil(repo.updateDefaultServingLastGrams,
                     "The write carries grams: nil, which clears the serving, not a resurrected 250 or 330.")
    }
}
