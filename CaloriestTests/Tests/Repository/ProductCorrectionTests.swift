import CaloriestStore
import XCTest
@testable import Caloriest

@MainActor
final class ProductCorrectionTests: LocalStoreTestCase {

    private let wrong = CachedMacros(kcal: 100, p: 10, f: 2, c: 8)
    private let corrected = CachedMacros(kcal: 150, p: 12, f: 5, c: 14)
    private let loggedWithWrong = CachedMacros(kcal: 200, p: 20, f: 4, c: 16)
    private let loggedWithCorrected = CachedMacros(kcal: 300, p: 24, f: 10, c: 28)

    private func seed(in data: LocalData) async throws -> String {
        let foods = FoodRepository(data: data)
        let id = try await foods.saveCustomFood(
            .makeMock(name: "Cottage cheese", brand: "Farm", per100g: wrong, defaultServingG: nil),
            uid: uid
        )
        try await foods.commitCart(
            items: [.library(id, grams: 200, logged: loggedWithWrong, day: "2026-12-20")],
            uid: uid
        )
        return id
    }

    private func correction(servingG: Double? = nil) -> ProductEdit {
        ProductEdit(name: "Cottage cheese", brand: "Farm", isLiquid: false, per100g: corrected, defaultServingG: servingG)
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

    func test_correction_changesTheProduct() async throws {
        let data = try await makeData()
        let id = try await seed(in: data)
        let foods = FoodRepository(data: data)

        try await foods.updateProduct(foodIdPath: id, to: correction(), updatesPastEntries: false, uid: uid)

        let product = try await unwrapped(foods.fetchFood(foodIdPath: id, uid: uid))
        XCTAssertEqual(product.per100g, corrected, "'Edit product' corrects the product itself.")
    }

    func test_correctionWithoutThePastEntries_keepsTheirNumbers() async throws {
        let data = try await makeData()
        let id = try await seed(in: data)

        try await FoodRepository(data: data).updateProduct(foodIdPath: id, to: correction(), updatesPastEntries: false, uid: uid)

        let entry = try await entries(on: "2026-12-20", in: data).first
        try assertMacros(entry?.cachedMacros, loggedWithWrong,
                         "CLAUDE.md: cachedMacros freeze at write. Without 'Update past entries too?' 200 g stays 200 kcal.")
        XCTAssertEqual(entry?.grams, 200)
    }

    func test_correctionWithThePastEntries_recomputesThemFromTheirGrams() async throws {
        let data = try await makeData()
        let id = try await seed(in: data)

        try await FoodRepository(data: data).updateProduct(foodIdPath: id, to: correction(), updatesPastEntries: true, uid: uid)

        let entry = try await entries(on: "2026-12-20", in: data).first
        try assertMacros(entry?.cachedMacros, loggedWithCorrected,
                         "'Update past entries too?' confirmed: 200 g of 150 kcal/100 g is 300 kcal, 24 P, 10 F, 28 C.")
        XCTAssertEqual(entry?.grams, 200, "A correction never changes the amount that was eaten.")
    }

    func test_correctionWithThePastEntries_reachesEveryDay_andOnlyThisProduct() async throws {
        let data = try await makeData()
        let id = try await seed(in: data)
        let foods = FoodRepository(data: data)
        let other = try await foods.saveCustomFood(.makeMock(name: "Rye bread"), uid: uid)
        let bread = CachedMacros(kcal: 100, p: 4, f: 2, c: 16)
        try await foods.commitCart(items: [
            .library(id, grams: 50, logged: CachedMacros(kcal: 50, p: 5, f: 1, c: 4), meal: .dinner, day: "2026-11-02"),
            .library(other, grams: 40, logged: bread, meal: .dinner, day: "2026-11-02")
        ], uid: uid)

        try await foods.updateProduct(foodIdPath: id, to: correction(), updatesPastEntries: true, uid: uid)

        let november = try await entries(on: "2026-11-02", in: data)
        try assertMacros(november.first { $0.foodId == id }?.cachedMacros, CachedMacros(kcal: 75, p: 6, f: 2.5, c: 7),
                         "Every past entry of the product is recomputed: 50 g of 150 kcal/100 g is 75 kcal.")
        try assertMacros(november.first { $0.foodId == other }?.cachedMacros, bread,
                         "Entries of other products keep their numbers.")
    }

    func test_correction_canRenameTheProductToo() async throws {
        let data = try await makeData()
        let id = try await seed(in: data)
        let foods = FoodRepository(data: data)
        let edit = ProductEdit(name: "Quark", brand: nil, isLiquid: false, per100g: corrected, defaultServingG: nil)

        try await foods.updateProduct(foodIdPath: id, to: edit, updatesPastEntries: false, uid: uid)

        let entry = try await entries(on: "2026-12-20", in: data).first
        XCTAssertEqual(entry?.name, "Quark", "AC-10: a new name shows on past rows, whatever was answered about the numbers.")
        XCTAssertNil(entry?.brand)
        try assertMacros(entry?.cachedMacros, loggedWithWrong, "The numbers of past rows were not asked for, so they stay.")
    }

    func test_correction_setsTheServing_andANonPositiveOneIsNoServing() async throws {
        let data = try await makeData()
        let id = try await seed(in: data)
        let foods = FoodRepository(data: data)

        try await foods.updateProduct(foodIdPath: id, to: correction(servingG: 180), updatesPastEntries: false, uid: uid)
        let withServing = try await foods.fetchFood(foodIdPath: id, uid: uid)
        XCTAssertEqual(withServing?.defaultServingG, 180, "The product form writes the serving it shows.")

        try await foods.updateProduct(foodIdPath: id, to: correction(servingG: 0), updatesPastEntries: false, uid: uid)
        let withoutServing = try await foods.fetchFood(foodIdPath: id, uid: uid)
        XCTAssertNil(withoutServing?.defaultServingG, "CLAUDE.md: clearing never persists 0; values ≤0 read as 'no portion'.")
    }

    func test_correction_isFollowedByRecipesThatUseTheProduct() async throws {
        let data = try await makeData()
        let id = try await seed(in: data)
        try await DishRepository(data: data, images: MockRecipeImageRepository()).saveDishUpsertingIngredients(
            dish: .makeMock(id: nil, name: "Syrnyky", ingredients: [
                .makeMock(ingredientId: id, name: "Cottage cheese", brand: "Farm", grams: 400, per100g: wrong, source: .userCreated)
            ]),
            history: [],
            uid: uid
        )
        let before = await data.value(.recipes).first
        try assertMacros(before?.totals, CachedMacros(kcal: 400, p: 40, f: 8, c: 32), "400 g of 100 kcal/100 g is 400 kcal.")

        try await FoodRepository(data: data).updateProduct(foodIdPath: id, to: correction(), updatesPastEntries: false, uid: uid)

        let after = await data.value(.recipes).first
        try assertMacros(after?.totals, CachedMacros(kcal: 600, p: 48, f: 20, c: 56),
                         "Design, decision 8: 'Recipes follow a later correction of a product.' 400 g of 150 kcal/100 g is 600 kcal.")
        try assertMacros(after?.ingredients.first?.per100g, corrected, "The ingredient shows the corrected product.")
    }
}
