import CaloriestStore
import XCTest
@testable import Caloriest

@MainActor
final class RecipeStorageTests: LocalStoreTestCase {

    private let zucchini = CachedMacros(kcal: 20, p: 1.5, f: 0.5, c: 3)
    private let beef = CachedMacros(kcal: 250, p: 26, f: 15, c: 0)
    private let apple = CachedMacros(kcal: 50, p: 0.5, f: 0.5, c: 11)
    private let sauceWithoutMacros = CachedMacros(kcal: 80, p: 0, f: 0, c: 0)

    private func stew(id: String? = nil, cookedWeightG: Double? = 600, appleGrams: Double = 100) -> Dish {
        .makeMock(
            id: id,
            name: "Stew",
            descriptionText: "Fry the beef first.\nThen everything else.",
            emoji: "🍲",
            ingredients: [
                .makeMock(ingredientId: nil, name: "Zucchini", grams: 300, per100g: zucchini, source: .userCreated),
                .makeMock(ingredientId: nil, name: "Beef", brand: "Farm", grams: 200, per100g: beef, source: .zakaz),
                .makeMock(ingredientId: nil, name: "Apple", grams: appleGrams, per100g: apple, source: .userCreated)
            ],
            rawWeightG: 0,
            cookedWeightG: cookedWeightG,
            totals: .zero,
            per100g: .zero
        )
    }

    private func dishes(_ data: LocalData) -> DishRepository {
        DishRepository(data: data, images: MockRecipeImageRepository())
    }

    private func assertMacros(
        _ actual: CachedMacros?,
        _ expected: CachedMacros,
        _ message: String,
        file: StaticString = #filePath,
        line: UInt = #line
    ) throws {
        let actual = try XCTUnwrap(actual, message, file: file, line: line)
        XCTAssertEqual(actual.kcal, expected.kcal, accuracy: 0.001, message, file: file, line: line)
        XCTAssertEqual(actual.p, expected.p, accuracy: 0.001, message, file: file, line: line)
        XCTAssertEqual(actual.f, expected.f, accuracy: 0.001, message, file: file, line: line)
        XCTAssertEqual(actual.c, expected.c, accuracy: 0.001, message, file: file, line: line)
    }

    func test_savedRecipe_readsBackWithItsIngredientsInOrder() async throws {
        let data = try await makeData()

        let id = try await dishes(data).saveDishUpsertingIngredients(dish: stew(), history: [], uid: uid)

        let saved = try await unwrapped(data.value(.recipes).first)
        XCTAssertEqual(saved.id, id, "The list names the recipe by the id the save answered with.")
        XCTAssertEqual(saved.name, "Stew")
        XCTAssertEqual(saved.ingredients.map(\.name), ["Zucchini", "Beef", "Apple"],
                       "The ingredients come back in the order they were added, not sorted.")
        XCTAssertEqual(saved.ingredients.map(\.grams), [300, 200, 100])
        XCTAssertEqual(saved.ingredients.map(\.brand), [nil, "Farm", nil])
        XCTAssertEqual(saved.ingredients.map(\.per100g), [zucchini, beef, apple])
        XCTAssertEqual(saved.ingredients.map(\.source), [.userCreated, .zakaz, .userCreated])
    }

    func test_savedRecipe_readsBackWithCookedWeightDescriptionAndEmoji() async throws {
        let data = try await makeData()

        try await dishes(data).saveDishUpsertingIngredients(dish: stew(), history: [], uid: uid)

        let saved = try await unwrapped(data.value(.recipes).first)
        XCTAssertEqual(saved.cookedWeightG, 600)
        XCTAssertEqual(saved.descriptionText, "Fry the beef first.\nThen everything else.")
        XCTAssertEqual(saved.emoji, "🍲")
    }

    func test_savedRecipe_totalsAreTheSumsOfItsIngredients() async throws {
        let data = try await makeData()

        try await dishes(data).saveDishUpsertingIngredients(dish: stew(), history: [], uid: uid)

        let saved = try await unwrapped(data.value(.recipes).first)
        try assertMacros(saved.totals, CachedMacros(kcal: 610, p: 57, f: 32, c: 20),
                         "300 g zucchini (60 kcal) + 200 g beef (500 kcal) + 100 g apple (50 kcal) = 610 kcal, " +
                             "57 P, 32 F, 20 C. Design 4.2: 'Totals are computed', never the numbers the screen sent.")
        XCTAssertEqual(saved.rawWeightG, 600, accuracy: 0.001, "The raw weight is the sum of the ingredients.")
    }

    func test_recipeWithCookedWeight_per100IsTotalsOverCookedWeight() async throws {
        let data = try await makeData()

        try await dishes(data).saveDishUpsertingIngredients(dish: stew(cookedWeightG: 500), history: [], uid: uid)

        let saved = try await unwrapped(data.value(.recipes).first)
        try assertMacros(saved.per100g, CachedMacros(kcal: 122, p: 11.4, f: 6.4, c: 4),
                         "RecipeMath: per 100 g = totals / cooked weight × 100. 610 kcal over 500 g is 122 kcal.")
    }

    func test_recipeWithoutCookedWeight_per100IsTotalsOverRawWeight() async throws {
        let data = try await makeData()

        try await dishes(data).saveDishUpsertingIngredients(dish: stew(cookedWeightG: nil, appleGrams: 500), history: [], uid: uid)

        let saved = try await unwrapped(data.value(.recipes).first)
        XCTAssertNil(saved.cookedWeightG, "No cooked weight was given, so none is stored: the recipe is a fixed one.")
        try assertMacros(saved.totals, CachedMacros(kcal: 810, p: 59, f: 34, c: 64), "60 + 500 + 250 kcal = 810 kcal.")
        try assertMacros(saved.per100g, CachedMacros(kcal: 81, p: 5.9, f: 3.4, c: 6.4),
                         "RecipeMath: without a cooked weight the raw weight (1000 g) is the effective one. 810 / 10 = 81 kcal.")
    }

    func test_recipeWithAnIngredientWithoutMacros_showsUnknownMacrosAndStillItsKcal() async throws {
        let data = try await makeData()
        let dish = Dish.makeMock(
            id: nil,
            name: "Zucchini with sauce",
            ingredients: [
                .makeMock(ingredientId: nil, name: "Zucchini", grams: 300, per100g: zucchini, source: .userCreated),
                .makeMock(ingredientId: nil, name: "Mystery sauce", grams: 100, per100g: sauceWithoutMacros, source: .zakaz)
            ],
            cookedWeightG: nil
        )

        try await dishes(data).saveDishUpsertingIngredients(dish: dish, history: [], uid: uid)

        let saved = try await unwrapped(data.value(.recipes).first)
        XCTAssertEqual(saved.totals.kcal, 140, accuracy: 0.001, "AC-11: the recipe still shows its kcal: 60 + 80 = 140.")
        XCTAssertEqual(saved.totals.p, 0, "AC-11: a recipe with an ingredient without macros shows '—' for its macros.")
        XCTAssertEqual(saved.totals.f, 0, "Not the 1.5 g of the zucchini alone: a part of the sum is not the sum.")
        XCTAssertEqual(saved.totals.c, 0)
        XCTAssertTrue(saved.totals.areMacrosUnknown, "Three zeros with kcal above 0 is what the app shows '—' for.")
        XCTAssertEqual(saved.per100g.kcal, 35, accuracy: 0.001, "140 kcal over 400 g is 35 kcal per 100 g.")
        XCTAssertTrue(saved.per100g.areMacrosUnknown, "Per 100 g the macros are unknown too.")
        XCTAssertEqual(saved.ingredients.map(\.per100g), [zucchini, sauceWithoutMacros],
                       "Each ingredient keeps its own numbers: the zucchini's macros are known.")
    }

    func test_savingAnEditedRecipe_replacesIt() async throws {
        let data = try await makeData()
        let repository = dishes(data)
        let id = try await repository.saveDishUpsertingIngredients(dish: stew(), history: [], uid: uid)
        var edited = try await unwrapped(data.value(.recipes).first)
        edited.name = "Autumn stew"
        edited.cookedWeightG = nil
        edited.descriptionText = nil
        edited.ingredients.removeLast()
        edited.ingredients[0].grams = 450

        let savedId = try await repository.saveDishUpsertingIngredients(dish: edited, history: [], uid: uid)

        let recipes = await data.value(.recipes)
        XCTAssertEqual(recipes.count, 1, "Saving an edited recipe changes it; it does not add a second one.")
        XCTAssertEqual(savedId, id, "The edited recipe keeps its id.")
        let saved = try XCTUnwrap(recipes.first)
        XCTAssertEqual(saved.name, "Autumn stew")
        XCTAssertNil(saved.cookedWeightG, "A cleared cooked weight is cleared.")
        XCTAssertNil(saved.descriptionText, "A cleared description is cleared.")
        XCTAssertEqual(saved.ingredients.map(\.name), ["Zucchini", "Beef"], "A removed ingredient is gone.")
        XCTAssertEqual(saved.ingredients.map(\.grams), [450, 200])
        try assertMacros(saved.totals, CachedMacros(kcal: 590, p: 58.75, f: 32.25, c: 13.5),
                         "450 g zucchini (90 kcal) + 200 g beef (500 kcal) = 590 kcal.")
    }

    func test_editingARecipe_doesNotChangeEntriesLoggedFromIt() async throws {
        let data = try await makeData()
        let repository = dishes(data)
        let id = try await repository.saveDishUpsertingIngredients(dish: stew(), history: [], uid: uid)
        let bowl = CachedMacros(kcal: 305, p: 28.5, f: 16, c: 10)
        try await FoodRepository(data: data).commitCart(
            items: [.recipe(id, grams: 300, logged: bowl, day: "2026-12-20")],
            uid: uid
        )
        var edited = try await unwrapped(data.value(.recipes).first)
        edited.ingredients[1].grams = 400

        try await repository.saveDishUpsertingIngredients(dish: edited, history: [], uid: uid)

        let past = try await entries(on: "2026-12-20", in: data)
        XCTAssertEqual(past.map(\.cachedMacros), [bowl], "Design 4.2: the nutrition on a diary entry is the fact of that day.")
    }

    func test_ingredientsOfARecipe_areNotProductsOfTheLibrary() async throws {
        let data = try await makeData()

        try await dishes(data).saveDishUpsertingIngredients(dish: stew(), history: [], uid: uid)

        let library = await data.value(.libraryFoods)
        XCTAssertTrue(library.isEmpty, "CLAUDE.md: ingredients live in their own namespace, not among the user's products.")
        let recent = await data.value(.recentIngredients)
        XCTAssertEqual(Set(recent.map(\.name)), ["Zucchini", "Beef", "Apple"],
                       "The ingredients of a saved recipe are offered again as recent ingredients.")
    }

    func test_rememberedIngredient_isARecentIngredient_notALibraryProduct() async throws {
        let data = try await makeData()
        let ingredients = IngredientRepository(data: data)

        let saved = try await ingredients.upsert(
            .makeMock(id: nil, name: "Beef", brand: "Farm", barcode: "4006381333931", per100g: beef, source: .zakaz),
            matching: [],
            uid: uid
        )

        let id = try XCTUnwrap(saved.id)
        XCTAssertNotNil(UUID(uuidString: id), "The remembered ingredient has a row id.")
        let recent = await data.value(.recentIngredients)
        XCTAssertEqual(recent.map(\.name), ["Beef"])
        XCTAssertEqual(recent.first?.per100g, beef)
        XCTAssertEqual(recent.first?.source, .zakaz)
        let library = await data.value(.libraryFoods)
        XCTAssertTrue(library.isEmpty, "Picking an ingredient does not add a product to the library.")
        let scanned = try await ingredients.findByBarcode("4006381333931", uid: uid)
        XCTAssertEqual(scanned?.id, id, "A scan in the recipe builder finds the ingredient that was used before.")
    }

    func test_recentIngredients_areOrderedByLastUse_newestFirst() async throws {
        let data = try await makeData(clock: tickingClock())
        let ingredients = IngredientRepository(data: data)
        let beefIngredient = Ingredient.makeMock(id: nil, name: "Beef", per100g: beef, source: .zakaz)
        let appleIngredient = Ingredient.makeMock(id: nil, name: "Apple", per100g: apple, source: .userCreated)

        try await ingredients.upsert(beefIngredient, matching: [], uid: uid)
        try await ingredients.upsert(appleIngredient, matching: [], uid: uid)
        let afterTwo = await data.value(.recentIngredients).map(\.name)
        try await ingredients.upsert(beefIngredient, matching: [], uid: uid)
        let afterReuse = await data.value(.recentIngredients).map(\.name)

        XCTAssertEqual(afterTwo, ["Apple", "Beef"], "Data model: ingredient history, recents by last use, newest first.")
        XCTAssertEqual(afterReuse, ["Beef", "Apple"], "Design 9: 'Recent ingredients: last use in a recipe.' Using it again moves it up.")
    }

    func test_ingredientOnly_isNotFoundByAScanOfTheLibrary_andAPickOfItBecomesAProduct() async throws {
        let data = try await makeData()
        let foods = FoodRepository(data: data)
        try await IngredientRepository(data: data).upsert(
            .makeMock(id: nil, name: "Beef", brand: "Farm", barcode: "4006381333931", per100g: beef, source: .zakaz),
            matching: [],
            uid: uid
        )

        let scannedBefore = try await foods.findByBarcode("4006381333931", uid: uid)
        XCTAssertNil(scannedBefore, "Design 9: rows that are not in the library need a filter on the scan.")

        let outcome = try await foods.commitCart(items: [
            .remote(slug: "zakaz-beef", barcode: "4006381333931", name: "Beef", brand: "Farm", per100g: beef, grams: 100,
                    logged: beef, day: "2026-12-20")
        ], uid: uid)

        XCTAssertTrue(outcome.reusedFoodIdPaths.isEmpty, "An ingredient of a recipe is not a product 'already in the library'.")
        let library = await data.value(.libraryFoods)
        XCTAssertEqual(library.map(\.name), ["Beef"], "The pick is a product of the library now.")
        XCTAssertEqual(library.first?.barcode, "04006381333931")
        let logged = try await entries(on: "2026-12-20", in: data)
        XCTAssertEqual(logged.map(\.foodId), [library.first?.id], "The entry belongs to the library product.")
        let scannedAfter = try await foods.findByBarcode("4006381333931", uid: uid)
        XCTAssertEqual(scannedAfter?.id, library.first?.id, "Now a scan finds it in the library.")
    }

    func test_theSameIngredientRememberedTwice_isOneIngredient() async throws {
        let data = try await makeData()
        let ingredients = IngredientRepository(data: data)
        let wanted = Ingredient.makeMock(id: nil, name: "Beef", brand: "Farm", per100g: beef, source: .zakaz)

        let first = try await ingredients.upsert(wanted, matching: [], uid: uid)
        let second = try await ingredients.upsert(wanted, matching: [], uid: uid)

        XCTAssertEqual(first.id, second.id, "The same product used again is the same ingredient.")
        let recent = await data.value(.recentIngredients)
        XCTAssertEqual(recent.count, 1, "The history of ingredients has it once.")
    }

    func test_import_recomputesTheTotals_neverTrustsThePayload() async throws {
        let data = try await makeData()
        var shared = stew()
        shared.totals = CachedMacros(kcal: 9999, p: 999, f: 999, c: 999)
        shared.per100g = CachedMacros(kcal: 1, p: 1, f: 1, c: 1)
        shared.rawWeightG = 5

        let imported = try await dishes(data).importDishes([shared], uid: uid)

        XCTAssertEqual(imported, 1)
        let saved = try await unwrapped(data.value(.recipes).first)
        try assertMacros(saved.totals, CachedMacros(kcal: 610, p: 57, f: 32, c: 20),
                         "CLAUDE.md: on import the totals are recomputed, never taken from the payload.")
        XCTAssertEqual(saved.rawWeightG, 600, accuracy: 0.001)
    }

    func test_import_skipsOnlyAnIdenticalRecipe() async throws {
        let data = try await makeData()
        let repository = dishes(data)
        try await repository.saveDishUpsertingIngredients(dish: stew(), history: [], uid: uid)

        let identical = try await repository.importDishes([stew()], uid: uid)
        let different = try await repository.importDishes([stew(appleGrams: 150)], uid: uid)

        XCTAssertEqual(identical, 0, "CLAUDE.md: only an identical recipe is skipped.")
        XCTAssertEqual(different, 1, "A recipe that differs in one amount is another recipe.")
        let recipes = await data.value(.recipes)
        XCTAssertEqual(recipes.count, 2)
    }

    func test_import_ofTheSameRecipeTwiceInOnePayload_addsItOnce() async throws {
        let data = try await makeData()

        let imported = try await dishes(data).importDishes([stew(), stew()], uid: uid)

        XCTAssertEqual(imported, 1)
        let recipes = await data.value(.recipes)
        XCTAssertEqual(recipes.count, 1)
    }

    func test_importedRecipe_getsItsOwnId() async throws {
        let data = try await makeData()
        let foreign = "AB12CD34-EF56-4A78-9B01-23456789ABCD"

        try await dishes(data).importDishes([stew(id: foreign)], uid: uid)

        let saved = try await unwrapped(data.value(.recipes).first)
        XCTAssertNotEqual(saved.id, foreign, "An imported recipe is a new row of this account, not the sender's row.")
        XCTAssertNotNil(saved.id.flatMap(UUID.init(uuidString:)))
    }
}
