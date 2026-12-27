import CaloriestStore
import XCTest
@testable import Caloriest

@MainActor
final class RecipeJourneyTests: JourneyTestCase {

    private func porridge(cookedWeight: String = "", in data: LocalData) async throws -> Dish {
        let oats = try await ownProduct("Oats", per100g: CachedMacros(kcal: 370, p: 13, f: 7, c: 60), in: data)
        let milk = try await ownProduct("Milk", per100g: CachedMacros(kcal: 50, p: 3, f: 2, c: 5), in: data)
        return try await saveRecipe("Porridge", of: [(oats, "100"), (milk, "200")], cookedWeight: cookedWeight, in: data)
    }

    private func addWhole(_ recipe: Dish, in data: LocalData) async {
        let adder = RecipeDiaryAdder(foodRepository: FoodRepository(data: data))
        await adder.addWholeRecipe(recipe, to: .breakfast, on: today, uid: uid)
        XCTAssertEqual(adder.addedMeal, .breakfast)
    }

    private func delete(_ recipe: Dish, in data: LocalData) async {
        let coordinator = RecipeDeletionCoordinator(imageRepository: MockRecipeImageRepository())
        coordinator.scheduleDeletion(of: recipe, repo: DishRepository(data: data), uid: uid, window: .milliseconds(50))
        await pollUntil(timeout: 5) { coordinator.pending.isEmpty }
    }

    func test_loggedRecipe_keepsItsNumbersInTheDiary_afterItIsEditedAndDeleted() async throws {
        let data = try await makeData()
        let porridge = try await porridge(in: data)
        await addWhole(porridge, in: data)
        let eaten = try await unwrapped(entries(on: today, in: data).first)
        XCTAssertEqual(eaten.grams, 300)
        XCTAssertEqual(eaten.cachedMacros, CachedMacros(kcal: 470, p: 19, f: 11, c: 70))

        let builder = builder(of: porridge, in: data)
        try builder.setGrams(rowId: unwrapped(builder.rows.first { $0.name == "Milk" }).rowId, text: "400")
        XCTAssertEqual(builder.totals.kcal, 570)
        let isSaved = await builder.save(uid: uid, history: [])
        XCTAssertTrue(isSaved)

        let edited = try await unwrapped(data.value(.recipes).first)
        XCTAssertEqual(edited.totals.kcal, 570)
        let afterTheEdit = await entries(on: today, in: data)
        XCTAssertEqual(afterTheEdit, [eaten])

        await delete(edited, in: data)

        let recipes = await data.value(.recipes)
        XCTAssertEqual(recipes, [])
        let afterTheDeletion = await entries(on: today, in: data)
        XCTAssertEqual(afterTheDeletion, [eaten], "What was eaten stays in the diary, with its name.")
    }

    func test_cookedRecipe_countsAPortionByTheCookedWeight_andAPastPortionStays() async throws {
        let data = try await makeData()
        let porridge = try await porridge(cookedWeight: "250", in: data)
        await addWhole(porridge, in: data)
        await add([(.recipe(porridge), "100")], to: .snacks, on: today, in: data)
        let rows = await entries(on: today, in: data)
        XCTAssertEqual(rows.map(\.grams), [250, 100])
        XCTAssertEqual(rows.map(\.cachedMacros.kcal), [470, 188], "The whole pot, then 100 g of the 250 g in it.")

        let builder = builder(of: porridge, in: data)
        builder.setCookedText("235")
        let isSaved = await builder.save(uid: uid, history: [])
        XCTAssertTrue(isSaved)
        let edited = try await unwrapped(data.value(.recipes).first)
        await add([(.recipe(edited), "100")], to: .dinner, on: today, in: data)

        let after = await entries(on: today, in: data)
        XCTAssertEqual(after.map(\.cachedMacros.kcal), [470, 188, 200])
    }
}
