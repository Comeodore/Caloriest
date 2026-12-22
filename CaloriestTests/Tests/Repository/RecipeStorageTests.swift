@preconcurrency import FirebaseFirestore
import XCTest
@testable import Caloriest

@MainActor
final class RecipeStorageTests: OfflineFirestoreTestCase {

    private let sharedPhoto = "https://caloriest-api.comeodore.services/v1/recipe-image/theirs"
    private let ownPhoto = "https://caloriest-api.comeodore.services/v1/recipe-image/mine"
    private let images = MockRecipeImageRepository()

    private var repository: DishRepository {
        DishRepository(db: db, images: images)
    }

    private func pancakes(grams: Double = 200, imageURL: String? = nil) -> Dish {
        Dish.makeMock(name: "Pancakes", imageURL: imageURL, ingredients: [.makeMock(name: "Flour", grams: grams)])
    }

    private func storedDishes() async throws -> [Dish] {
        try await cachedDocuments(FirestorePaths.dishes(db, uid)).map { try $0.data(as: Dish.self) }
    }

    private func storedIngredients() async throws -> [QueryDocumentSnapshot] {
        try await cachedDocuments(FirestorePaths.ingredients(db, uid))
    }

    private func waitForPhoto(_ url: String) async {
        let query = repository.dishesQuery(uid: uid)
        await assertFinishesOffline("photo \(url)") {
            for await answer in query.snapshots() {
                if case let .success(snapshot) = answer, snapshot.documents.first?.get("imageURL") as? String == url { return }
            }
        }
    }

    func test_sharedRecipe_withTheNameOfAnOwnOne_isAdded() async throws {
        _ = try await repository.importDishes([pancakes(grams: 200)], uid: uid)

        let added = try await repository.importDishes([pancakes(grams: 350)], uid: uid)

        let stored = try await storedDishes()
        XCTAssertEqual(added, 1)
        XCTAssertEqual(stored.compactMap { $0.ingredients.first?.grams }.sorted(), [200, 350])
    }

    func test_theVerySameSharedRecipe_isNotAddedTwice() async throws {
        _ = try await repository.importDishes([pancakes()], uid: uid)

        let added = try await repository.importDishes([pancakes(), pancakes()], uid: uid)

        let stored = try await storedDishes()
        XCTAssertEqual(added, 0)
        XCTAssertEqual(stored.count, 1)
    }

    func test_importedRecipe_getsItsOwnCopyOfThePhoto() async throws {
        images.copyHandler = { [ownPhoto] id in
            XCTAssertEqual(id, "theirs")
            return UploadedRecipeImage(id: "mine", url: ownPhoto)
        }

        _ = try await repository.importDishes([pancakes(imageURL: sharedPhoto)], uid: uid)

        await waitForPhoto(ownPhoto)
    }

    func test_importedRecipe_keepsTheOriginalPhoto_whenItCannotBeCopied() async throws {
        let asked = expectation(description: "copy asked")
        images.copyHandler = { _ in
            asked.fulfill()
            throw RecipeImageError.offline
        }

        _ = try await repository.importDishes([pancakes(imageURL: sharedPhoto)], uid: uid)

        await fulfillment(of: [asked], timeout: 2)
        await waitForPhoto(sharedPhoto)
    }

    func test_savingAnOldRecipe_keepsNewerIngredientData() async throws {
        let newer = CachedMacros(kcal: 340, p: 11, f: 1, c: 71)
        try FirestorePaths.ingredients(db, uid).document("flour")
            .setData(from: Ingredient.makeMock(id: "flour", name: "Flour", per100g: newer, emoji: "🌾"))
        let old = DishIngredient.makeMock(ingredientId: "ingredients/flour", name: "Flour", emoji: "🍞")

        _ = try await repository.saveDishUpsertingIngredients(
            dish: .makeMock(name: "Pancakes", ingredients: [old]), history: [], uid: uid
        )

        let stored = try await storedIngredients()
        XCTAssertEqual(stored.count, 1)
        XCTAssertEqual(try stored.first?.data(as: Ingredient.self).per100g, newer)
        XCTAssertEqual(stored.first?.get("emoji") as? String, "🌾")
    }

    func test_savingARecipe_recognisesAnIngredient_outsideTheRecentOnes() async throws {
        try FirestorePaths.ingredients(db, uid).document("flour")
            .setData(from: Ingredient.makeMock(id: "flour", name: "Flour"))
        let withoutLink = DishIngredient.makeMock(ingredientId: nil, name: "Flour")

        _ = try await repository.saveDishUpsertingIngredients(
            dish: .makeMock(name: "Pancakes", ingredients: [withoutLink]), history: [], uid: uid
        )

        let stored = try await storedIngredients()
        XCTAssertEqual(stored.map(\.documentID), ["flour"])
    }

    func test_deletedRecipe_isToldApartFromAnUnknownOne() async throws {
        let id = try await repository.saveDishUpsertingIngredients(dish: pancakes(), history: [], uid: uid)
        let existing = await repository.isDeleted(dishId: id, uid: uid)
        let unknown = await repository.isDeleted(dishId: "never-seen", uid: uid)
        XCTAssertFalse(existing)
        XCTAssertFalse(unknown)

        try await repository.deleteDish(id: id, uid: uid) {}

        let deleted = await repository.isDeleted(dishId: id, uid: uid)
        XCTAssertTrue(deleted)
    }

    func test_photoIsInUse_whileAnyRecipeStillShowsIt() async throws {
        _ = try await repository.importDishes([pancakes(imageURL: ownPhoto)], uid: uid)

        let usesOwn = await repository.isPhotoInUse(id: "mine", uid: uid)
        let usesOther = await repository.isPhotoInUse(id: "theirs", uid: uid)

        XCTAssertTrue(usesOwn)
        XCTAssertFalse(usesOther)
    }

    func test_photoIsNoLongerInUse_afterItsOnlyRecipeIsDeleted() async throws {
        _ = try await repository.importDishes([pancakes(imageURL: ownPhoto)], uid: uid)
        let recipes = try await storedDishes()
        let id = try XCTUnwrap(recipes.first?.id)

        try await repository.deleteDish(id: id, uid: uid) {}

        let isInUse = await repository.isPhotoInUse(id: "mine", uid: uid)
        XCTAssertFalse(isInUse)
    }
}
