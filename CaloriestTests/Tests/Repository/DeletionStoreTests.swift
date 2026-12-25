import CaloriestStore
import XCTest
@testable import Caloriest

@MainActor
final class DeletionStoreTests: LocalStoreTestCase {

    private let bread = CachedMacros(kcal: 250, p: 8, f: 3, c: 48)
    private let slice = CachedMacros(kcal: 100, p: 3.2, f: 1.2, c: 19.2)
    private let twoSlices = CachedMacros(kcal: 200, p: 6.4, f: 2.4, c: 38.4)

    private func seed(in data: LocalData) async throws -> String {
        let foods = FoodRepository(data: data)
        let id = try await foods.saveCustomFood(
            .makeMock(name: "Rye bread", brand: "Kyivkhlib", barcode: "4006381333931", per100g: bread, emoji: "🍞"),
            uid: uid
        )
        try await foods.commitCart(items: [
            .library(id, grams: 40, logged: slice, meal: .breakfast, day: "2026-12-20"),
            .library(id, grams: 80, logged: twoSlices, meal: .dinner, day: "2026-12-20")
        ], uid: uid)
        return id
    }

    func test_deletingAProduct_removesItFromTheLibrary() async throws {
        let data = try await makeData()
        let id = try await seed(in: data)
        let foods = FoodRepository(data: data)

        try await foods.deleteFood(foodId: id, uid: uid)

        let library = await data.value(.libraryFoods)
        XCTAssertTrue(library.isEmpty, "A deleted product is no longer in the library.")
        let fetched = try await foods.fetchFood(foodIdPath: id, uid: uid)
        XCTAssertNil(fetched, "A deleted product cannot be opened as a product.")
        let scanned = try await foods.findByBarcode("4006381333931", uid: uid)
        XCTAssertNil(scanned, "Design 9: hidden rows need a filter on the scan. The barcode of a deleted product is free.")
    }

    func test_deletingAProduct_leavesPastDiaryEntriesIntactAndReadable() async throws {
        let data = try await makeData()
        let id = try await seed(in: data)

        try await FoodRepository(data: data).deleteFood(foodId: id, uid: uid)

        let past = try await entries(on: "2026-12-20", in: data)
        XCTAssertEqual(past.count, 2, "CLAUDE.md: deleting a Food leaves diary history untouched by design.")
        XCTAssertEqual(past.map(\.name), ["Rye bread", "Rye bread"], "The past rows still show the product's name.")
        XCTAssertEqual(past.map(\.brand), ["Kyivkhlib", "Kyivkhlib"])
        XCTAssertEqual(past.map(\.emoji), ["🍞", "🍞"])
        let breakfast = try XCTUnwrap(past.first { $0.meal == .breakfast })
        let dinner = try XCTUnwrap(past.first { $0.meal == .dinner })
        XCTAssertEqual(breakfast.cachedMacros, slice, "The past rows keep their calories and macros.")
        XCTAssertEqual(breakfast.grams, 40)
        XCTAssertEqual(dinner.cachedMacros, twoSlices, "The past rows keep their calories and macros.")
        XCTAssertEqual(dinner.grams, 80)
    }

    func test_deletingAProductThatARecipeUses_keepsTheRecipeWhole() async throws {
        let data = try await makeData()
        let foods = FoodRepository(data: data)
        let id = try await foods.saveCustomFood(
            .makeMock(name: "Rye bread", brand: "Kyivkhlib", per100g: bread, defaultServingG: nil),
            uid: uid
        )
        try await DishRepository(data: data, images: MockRecipeImageRepository()).saveDishUpsertingIngredients(
            dish: .makeMock(id: nil, name: "Toast", ingredients: [
                .makeMock(ingredientId: id, name: "Rye bread", brand: "Kyivkhlib", grams: 80, per100g: bread, source: .userCreated)
            ]),
            history: [],
            uid: uid
        )

        try await foods.deleteFood(foodId: id, uid: uid)

        let library = await data.value(.libraryFoods)
        XCTAssertTrue(library.isEmpty, "The product leaves the library.")
        let recipe = try await unwrapped(data.value(.recipes).first, "Design 9: a product in use is hidden, not deleted.")
        XCTAssertEqual(recipe.ingredients.map(\.name), ["Rye bread"], "The recipe keeps its ingredient.")
        XCTAssertEqual(recipe.ingredients.map(\.grams), [80])
        XCTAssertEqual(recipe.totals.kcal, 200, accuracy: 0.001, "80 g of 250 kcal/100 g is still 200 kcal.")
    }

    func test_deletingAProductThatWasNeverLogged_removesIt() async throws {
        let data = try await makeData()
        let foods = FoodRepository(data: data)
        let id = try await foods.saveCustomFood(.makeMock(name: "Typo"), uid: uid)

        try await foods.deleteFood(foodId: id, uid: uid)

        let library = await data.value(.libraryFoods)
        XCTAssertTrue(library.isEmpty)
        let uuid = try XCTUnwrap(RowID.uuid(id))
        let row = try await data.store.read(.product(uuid))
        XCTAssertNil(row, "Design 4.2: a removed product without history is really deleted.")
    }

    func test_deletingADiaryEntry_removesOnlyIt() async throws {
        let data = try await makeData()
        let id = try await seed(in: data)
        let before = try await entries(on: "2026-12-20", in: data)
        let doomed = try XCTUnwrap(before.first { $0.meal == .breakfast }?.id)
        let kept = try XCTUnwrap(before.first { $0.meal == .dinner }?.id)

        try await DiaryRepository(data: data).deleteEntry(id: doomed, uid: uid)

        let after = try await entries(on: "2026-12-20", in: data)
        XCTAssertEqual(after.map(\.id), [kept], "Only the deleted entry leaves the day.")
        XCTAssertEqual(after.map(\.cachedMacros), [twoSlices], "The other entry keeps its numbers.")
        let library = await data.value(.libraryFoods)
        XCTAssertEqual(library.map(\.id), [id], "Deleting an entry never deletes its product.")
    }

    func test_deletingADiaryEntry_twice_isHarmless() async throws {
        let data = try await makeData()
        _ = try await seed(in: data)
        let doomed = try await unwrapped(entries(on: "2026-12-20", in: data).first?.id)
        let diary = DiaryRepository(data: data)

        try await diary.deleteEntry(id: doomed, uid: uid)
        try await diary.deleteEntry(id: doomed, uid: uid)

        let after = try await entries(on: "2026-12-20", in: data)
        XCTAssertEqual(after.count, 1, "The second delete of the same row (Undo window, then the editor) changes nothing.")
    }

    func test_deletingAnEntryWithAnIdThatIsNoRow_changesNothing() async throws {
        let data = try await makeData()
        _ = try await seed(in: data)

        try await DiaryRepository(data: data).deleteEntry(id: "mock-entry-1", uid: uid)

        let after = try await entries(on: "2026-12-20", in: data)
        XCTAssertEqual(after.count, 2, "Garbage is no row: nothing is deleted.")
    }

    func test_deletingARecipeThatWasLogged_keepsTheDiaryEntry() async throws {
        let data = try await makeData()
        let dishes = DishRepository(data: data, images: MockRecipeImageRepository())
        let dishId = try await dishes.saveDishUpsertingIngredients(
            dish: .makeMock(id: nil, name: "Borscht", emoji: "🍲"),
            history: [],
            uid: uid
        )
        let bowl = CachedMacros(kcal: 300, p: 15, f: 6, c: 30)
        try await FoodRepository(data: data).commitCart(
            items: [.recipe(dishId, grams: 300, logged: bowl, day: "2026-12-20")],
            uid: uid
        )

        try await dishes.deleteDish(id: dishId, uid: uid) {}

        let recipes = await data.value(.recipes)
        XCTAssertTrue(recipes.isEmpty, "The deleted recipe leaves the Recipes tab.")
        let isDeleted = await dishes.isDeleted(dishId: dishId, uid: uid)
        XCTAssertTrue(isDeleted, "The recipe is deleted for every screen that asks.")
        let past = try await entries(on: "2026-12-20", in: data)
        XCTAssertEqual(past.map(\.name), ["Borscht"], "Design 4.1: a deleted recipe with history stays hidden; its rows stay readable.")
        XCTAssertEqual(past.map(\.cachedMacros), [bowl], "The logged calories stay.")
        XCTAssertEqual(past.map(\.grams), [300])
    }

    func test_deletingALoggedRecipeWithAPhoto_takesThePhotoOffPastRows() async throws {
        let data = try await makeData()
        let dishes = DishRepository(data: data, images: MockRecipeImageRepository())
        let dishId = try await dishes.saveDishUpsertingIngredients(
            dish: .makeMock(id: nil, name: "Borscht", emoji: "🍲",
                            imageURL: "https://caloriest-api.comeodore.services/v1/recipe-image/abc_123-XY"),
            history: [],
            uid: uid
        )
        try await FoodRepository(data: data).commitCart(
            items: [.recipe(dishId, grams: 300, logged: CachedMacros(kcal: 300, p: 15, f: 6, c: 30), day: "2026-12-20")],
            uid: uid
        )

        try await dishes.deleteDish(id: dishId, uid: uid) {}

        let past = try await unwrapped(entries(on: "2026-12-20", in: data).first)
        XCTAssertNil(past.imageURL, "CLAUDE.md: deleting a dish strips the photo from past rows; never a broken image.")
        XCTAssertEqual(past.emoji, "🍲", "The row degrades photo → emoji.")
    }

    func test_deletingARecipeThatWasNeverLogged_removesIt() async throws {
        let data = try await makeData()
        let dishes = DishRepository(data: data, images: MockRecipeImageRepository())
        let dishId = try await dishes.saveDishUpsertingIngredients(dish: .makeMock(id: nil, name: "Borscht"), history: [], uid: uid)

        try await dishes.deleteDish(id: dishId, uid: uid) {}

        let recipes = await data.value(.recipes)
        XCTAssertTrue(recipes.isEmpty)
        let isDeleted = await dishes.isDeleted(dishId: dishId, uid: uid)
        XCTAssertTrue(isDeleted)
    }

    func test_recipeThatIsSaved_isNotDeleted() async throws {
        let data = try await makeData()
        let dishes = DishRepository(data: data, images: MockRecipeImageRepository())
        let dishId = try await dishes.saveDishUpsertingIngredients(dish: .makeMock(id: nil, name: "Borscht"), history: [], uid: uid)

        let isDeleted = await dishes.isDeleted(dishId: dishId, uid: uid)

        XCTAssertFalse(isDeleted, "A recipe in the list is not a deleted one.")
    }
}
