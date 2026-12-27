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
                per100g: CachedMacros(kcal: 5, p: 0.1, f: 0, c: 0.8)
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

    private func makeSheetPanDraft() -> RecipeDraftViewModel {
        let vm = makeVM()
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

    func test_recipeWithoutAName_cannotGoOn() {
        let vm = makeVM()
        XCTAssertFalse(vm.canProceedFromName,
                       "Next needs a non-empty name — fresh draft starts gated.")
        vm.name = "   "
        XCTAssertFalse(vm.canProceedFromName,
                       "Whitespace-only name is not a name.")
        vm.name = "Раф"
        XCTAssertTrue(vm.canProceedFromName,
                      "A non-empty name unlocks Next.")
    }

    func test_1gAnd5000g_areAllowedAmounts() {
        let vm = makeVM()
        vm.appendIngredients([
            Ingredient.makeMock(id: "ing-1", name: "A"),
            Ingredient.makeMock(id: "ing-2", name: "B")
        ])
        vm.setGrams(rowId: vm.rows[0].rowId, text: "1")
        vm.setGrams(rowId: vm.rows[1].rowId, text: "5000")
        XCTAssertTrue(vm.canProceedFromIngredients,
                      "1 and 5000 are both inclusive bounds of the grams range.")
    }

    func test_ingredient_keepsItsPictureInTheRecipe() {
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
            "RecipeDraftViewModel.buildDish must carry row.imageURL into the frozen DishIngredient snapshot."
        )
    }

    func test_ingredient_keepsItsSourceInTheRecipe() {
        let vm = makeVM()
        vm.appendIngredients([
            Ingredient.makeMock(id: "ing-source", name: "Espresso", source: .off)
        ])
        vm.setGrams(rowId: vm.rows[0].rowId, text: "40")

        let dish = vm.buildDish()

        XCTAssertEqual(
            dish.ingredients[0].source,
            .off,
            "RecipeDraftViewModel.buildDish must carry row.source into the frozen DishIngredient snapshot."
        )
    }

    func test_clearedCookedWeight_countsByTheRawWeightAgain() {
        let vm = makeSheetPanDraft()
        XCTAssertTrue(vm.isFixed,
                      "No cooked weight entered ≡ FIXED.")
        vm.setCookedText("1100")
        XCTAssertFalse(vm.isFixed,
                       "Entering a plausible cooked weight flips the derived mode to RESCALED.")
        vm.setCookedText("")
        XCTAssertTrue(vm.isFixed,
                      "Clearing the field returns the recipe to fixed.")
        XCTAssertNil(vm.cookedWeightG,
                     "Cleared cooked weight persists as nil, not 0.")
    }

    func test_doubtfulCookedWeight_isNotUsedWhileTyping_andNeverReplaced() {
        let vm = makeSheetPanDraft()
        vm.setCookedText("1100")
        vm.setCookedText("9")
        XCTAssertNil(vm.cookedWeightG, "9 g is below 25% of raw 1400: the preview must not use it, nor the old 1100.")
        XCTAssertEqual(vm.cookedWeightText, "9")
        XCTAssertEqual(vm.cookedProblem, .doubtful)
        XCTAssertFalse(vm.showsCookedProblem(whileTyping: true), "9 can still become 900.")
        XCTAssertTrue(vm.showsCookedProblem(whileTyping: false))
    }

    func test_openedRecipe_hasUnsavedChangesOnlyWhileAnAmountDiffers() {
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
                       "Editing is the same form as creating, prefilled — opening an existing recipe untouched is " +
                           "clean.")
        let rowId = vm.rows[0].rowId
        vm.setGrams(rowId: rowId, text: "45")
        XCTAssertTrue(vm.isDirty,
                      "Editing a row's grams diverges from the loaded baseline → dirty.")
        vm.setGrams(rowId: rowId, text: "40")
        XCTAssertFalse(vm.isDirty,
                       "Restoring the original grams returns the signature to the baseline → clean again.")
    }

    func test_undoneDeletion_bringsTheIngredientBackToItsPlaceWithItsAmount() {
        let vm = makeRafDraft()
        let middle = vm.rows[1]
        vm.deleteRow(rowId: middle.rowId)
        vm.undoRowDeletion()
        XCTAssertEqual(vm.rows.map(\.name), ["Espresso", "Cream 20%", "Vanilla Sugar"],
                       "Undo restores the row at its original position, not appended at the end.")
        XCTAssertEqual(vm.rows[1].gramsText, "100",
                       "Undo restores the full row snapshot including its typed grams.")
        XCTAssertNil(vm.pendingRowDeletion,
                     "Undo consumes the pending deletion so the toast dismisses.")
    }

    func test_save_writesTheRecipeWithItsIngredientsAndNumbers() async {
        let repo = MockDishRepository()
        repo.saveDishHandler = { _, _, _ in "dish-raf" }
        let vm = makeRafDraft(repo: repo)

        let saved = await vm.save(uid: "uid-recipes", history: [])

        XCTAssertTrue(saved,
                      "A valid draft commits and the builder closes.")
        XCTAssertFalse(vm.saving,
                       "The save machine resets `saving` after the repository returns.")
        XCTAssertNil(vm.saveError,
                     "A successful commit leaves no saveError.")
        XCTAssertEqual(repo.saveDishCallCount, 1,
                       "Save is one write — exactly one repository call per tap.")
        XCTAssertEqual(repo.saveDishLastUid, "uid-recipes",
                       "The commit targets the signed-in uid's namespace.")
        let dish = repo.saveDishLastDish
        XCTAssertEqual(dish?.name, "Раф",
                       "Dish name comes from the trimmed draft name.")
        XCTAssertEqual(dish?.isLiquid, true,
                       "The name-screen Liquid switcher lands as dish-level isLiquid.")
        XCTAssertNil(dish?.cookedWeightG,
                     "No cooked weight typed → FIXED recipe persists nil.")
        XCTAssertEqual(dish?.rawWeightG ?? -1, 155, accuracy: 0.001,
                       "Раф fixture: rawWeightG = 40 + 100 + 15 = 155.")
        XCTAssertEqual(dish?.totals.kcal ?? -1, 269, accuracy: 0.001,
                       "Раф fixture: totals.kcal = 2 + 207 + 60 = 269, hand-computed.")
        XCTAssertEqual(dish?.per100g.kcal ?? -1, 173.5483871, accuracy: 0.001,
                       "Раф fixture: per100g.kcal = 269 × 100 / 155.")
        XCTAssertEqual(dish?.ingredients.map(\.name), ["Espresso", "Cream 20%", "Vanilla Sugar"],
                       "Embedded snapshots preserve the draft row order.")
        XCTAssertEqual(dish?.ingredients.map(\.grams) ?? [], [40, 100, 15],
                       "Раф fixture: snapshot grams are the typed inline values.")
        XCTAssertEqual(dish?.ingredients[0].per100g.kcal ?? -1, 5, accuracy: 0.001,
                       "per100g is a snapshot at add time, frozen onto the recipe.")
    }

    func test_failedSave_isShown_andCanBeTriedAgain() async {
        let repo = MockDishRepository()
        repo.saveDishHandler = { _, _, _ in
            throw NSError(domain: "store", code: 14,
                          userInfo: [NSLocalizedDescriptionKey: "offline"])
        }
        let vm = makeRafDraft(repo: repo)

        let saved = await vm.save(uid: "uid-recipes", history: [])

        XCTAssertFalse(saved,
                       "A failed save must not report success — the builder stays open.")
        XCTAssertEqual(vm.saveError, .commitFailed("offline"),
                       "The save machine surfaces the underlying error message for the review-step caption.")
        XCTAssertFalse(vm.saving,
                       "`saving` resets on failure so the Save CTA re-enables for a retry.")
    }

    func test_description_isCutAt2000Characters() {
        let vm = makeVM()
        let tooLong = String(repeating: "x", count: 2500)

        vm.setDescriptionText(tooLong)

        XCTAssertEqual(
            vm.descriptionText.count, 2000,
            "The description is capped at 2000 — RecipeDraftViewModel.descriptionMaxLength mirrors " +
                "RecipeMath.descriptionLengthRange.upperBound. Typed input beyond the cap must be truncated live, " +
                "mirroring setGrams/setCookedText's sanitize-on-keystroke behaviour."
        )
        XCTAssertEqual(
            vm.descriptionText, String(repeating: "x", count: 2000),
            "The cap must keep the FIRST 2000 characters (a prefix), not the last 2000 or a truncated-then-reordered value."
        )
    }

    func test_typedDescription_isAnUnsavedChange_untilItIsTakenBack() {
        let vm = makeVM()
        XCTAssertFalse(vm.isDirty, "A fresh draft with no description edits starts clean.")

        vm.setDescriptionText("A note about this recipe.")
        XCTAssertTrue(
            vm.isDirty,
            "isDirty tracks changes of the description — typing a description must flip the draft dirty, mirroring " +
                "how a typed name flips it dirty."
        )

        vm.setDescriptionText("")
        XCTAssertFalse(vm.isDirty, "Restoring the original empty description returns the signature to baseline.")
    }

    func test_failedPhoto_canBeSentAgain() async {
        let imageRepo = MockRecipeImageRepository()
        var shouldFail = true
        imageRepo.uploadHandler = { _ in
            if shouldFail {
                throw ProxyError.offline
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
            "retryPhotoUpload must re-attempt the same failed image and can resolve to .uploaded on a successful retry."
        )
        XCTAssertEqual(imageRepo.uploadCallCount, 2, "The retry must call upload again, not reuse a cached failure.")
    }

    func test_failedNewPhoto_keepsTheOldOne() async {
        let originalURL = "https://caloriest-api.comeodore.services/v1/recipe-image/orig123"
        let dish = Dish.makeMock(
            id: "dish-1", name: "Раф", imageURL: originalURL,
            ingredients: [DishIngredient.makeMock(name: "Espresso", grams: 40)], rawWeightG: 40
        )
        let dishRepo = MockDishRepository()
        let imageRepo = MockRecipeImageRepository()
        imageRepo.uploadHandler = { _ in throw ProxyError.offline }
        let vm = RecipeDraftViewModel(dish: dish, dishRepository: dishRepo, imageRepository: imageRepo)
        vm.setPhoto(makeImage())

        let saved = await vm.save(uid: "uid-recipes", history: [])

        XCTAssertTrue(saved, "The recipe itself remains valid and must save even though the photo replacement failed.")
        XCTAssertEqual(
            dishRepo.saveDishLastDish?.imageURL, originalURL,
            "Regression: the committed dish must keep the previous photo url when the replacement upload failed."
        )
        XCTAssertEqual(
            vm.photoSaveOutcome, .keptPrevious,
            "photoSaveOutcome must report .keptPrevious, distinguishing this from a brand-new recipe's .dropped " +
                "outcome."
        )
        await vm.photoCleanupTask?.value
        XCTAssertEqual(
            imageRepo.deleteCallCount, 0,
            "Regression: cleanup must never delete the previous id when the previous photo is the one actually being " +
                "kept and saved (savedId == the previous id)."
        )
    }

    func test_removedPhoto_leavesTheRecipeAndTheServer() async {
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
            "An explicit removePhoto, then save → imageURL nil — the committed dish must have no photo."
        )
        await vm.photoCleanupTask?.value
        XCTAssertEqual(
            imageRepo.deleteCallCount, 1,
            "The previous id IS cleaned — the orphaned previous photo must be deleted after the save commits."
        )
        XCTAssertEqual(
            imageRepo.deletedIds, ["orig123"],
            "The exact previous id, extracted from the ORIGINAL dish.imageURL, must be the one deleted."
        )
    }

    func test_secondPickedPhoto_isTheSavedOne_andTheFirstIsDeleted() async throws {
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
            "Two picks (A then B) → only B is saved — the SECOND pick's uploaded url must be the one persisted, even " +
                "though A's upload also eventually resolves in the background."
        )
        await vm.photoCleanupTask?.value
        XCTAssertEqual(
            imageRepo.deletedIds, ["id-A"],
            "A's id is cleaned — the first pick's orphaned uploaded id must be deleted after save, while B's id (the " +
                "one actually saved) must survive."
        )
    }

    func test_save_waitsForThePhotoThatIsBeingSent() async {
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
            "Save awaits an in-flight upload — the dish repository must not be called while the photo upload is " +
                "still pending."
        )

        await releaseGate.open()
        let saved = await saveTask.value

        XCTAssertTrue(saved, "save() completes once the awaited upload resolves.")
        XCTAssertEqual(
            dishRepo.saveDishLastDish?.imageURL, "https://caloriest-api.comeodore.services/v1/recipe-image/slow-id",
            "The resolved upload's url must be the one actually committed once save() proceeds."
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
