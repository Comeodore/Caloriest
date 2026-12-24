import CaloriestStore
import XCTest
@testable import Caloriest

@MainActor
final class ProductRenameTests: LocalStoreTestCase {

    private let oatMilk = CachedMacros(kcal: 46, p: 1, f: 1.5, c: 6.7)
    private let oats = CachedMacros(kcal: 370, p: 13, f: 7, c: 60)
    private let morning = CachedMacros(kcal: 92, p: 2, f: 3, c: 13.4)
    private let evening = CachedMacros(kcal: 69, p: 1.5, f: 2.25, c: 10.05)

    private func seed(in data: LocalData) async throws -> String {
        let foods = FoodRepository(data: data)
        let id = try await foods.saveCustomFood(
            .makeMock(name: "Oat milk", brand: "Alpro", per100g: oatMilk, defaultServingG: nil),
            uid: uid
        )
        try await foods.commitCart(items: [
            .library(id, grams: 200, logged: morning, meal: .breakfast, day: "2026-12-20"),
            .library(id, grams: 150, logged: evening, meal: .dinner, day: "2026-12-21")
        ], uid: uid)
        try await DishRepository(data: data, images: MockRecipeImageRepository()).saveDishUpsertingIngredients(
            dish: .makeMock(id: nil, name: "Porridge", ingredients: [
                .makeMock(ingredientId: id, name: "Oat milk", brand: "Alpro", grams: 300, per100g: oatMilk, source: .userCreated),
                .makeMock(ingredientId: nil, name: "Oats", grams: 60, per100g: oats, source: .userCreated)
            ]),
            history: [],
            uid: uid
        )
        return id
    }

    func test_rename_changesTheNameInTheLibrary() async throws {
        let data = try await makeData()
        let id = try await seed(in: data)

        try await FoodRepository(data: data).applyIdentityEdit(foodIdPath: id, name: "Oat drink", brand: "Oatly", uid: uid)

        let library = await data.value(.libraryFoods)
        XCTAssertEqual(library.map(\.name), ["Oat drink"], "AC-10: the renamed product is in the library once, under its new name.")
        XCTAssertEqual(library.first?.brand, "Oatly")
        XCTAssertEqual(library.first?.id, id, "A rename keeps the product: it is not a new one.")
        XCTAssertEqual(library.first?.per100g, oatMilk, "A rename never changes the product's numbers.")
    }

    func test_rename_changesTheNameOnEveryPastDiaryEntry() async throws {
        let data = try await makeData()
        let id = try await seed(in: data)

        try await FoodRepository(data: data).applyIdentityEdit(foodIdPath: id, name: "Oat drink", brand: "Oatly", uid: uid)

        let first = try await entries(on: "2026-12-20", in: data)
        let second = try await entries(on: "2026-12-21", in: data)
        XCTAssertEqual(first.map(\.name), ["Oat drink"], "AC-10: renaming changes the name on every past diary row at once.")
        XCTAssertEqual(second.map(\.name), ["Oat drink"], "AC-10: every past row, not only the newest day.")
        XCTAssertEqual(first.map(\.brand), ["Oatly"])
        XCTAssertEqual(second.map(\.brand), ["Oatly"])
    }

    func test_rename_doesNotChangeTheCaloriesOfPastEntries() async throws {
        let data = try await makeData()
        let id = try await seed(in: data)

        try await FoodRepository(data: data).applyIdentityEdit(foodIdPath: id, name: "Oat drink", brand: "Oatly", uid: uid)

        let first = try await entries(on: "2026-12-20", in: data)
        let second = try await entries(on: "2026-12-21", in: data)
        XCTAssertEqual(first.map(\.cachedMacros), [morning], "CLAUDE.md: cachedMacros freeze at write. 200 g stays 92 kcal.")
        XCTAssertEqual(second.map(\.cachedMacros), [evening], "150 g stays 69 kcal.")
        XCTAssertEqual(first.map(\.grams), [200])
        XCTAssertEqual(second.map(\.grams), [150])
        XCTAssertEqual(first.map(\.meal), [.breakfast])
        XCTAssertEqual(second.map(\.meal), [.dinner])
    }

    func test_rename_changesTheNameInRecipesThatUseTheProduct() async throws {
        let data = try await makeData()
        let id = try await seed(in: data)

        try await FoodRepository(data: data).applyIdentityEdit(foodIdPath: id, name: "Oat drink", brand: "Oatly", uid: uid)

        let recipes = await data.value(.recipes)
        XCTAssertEqual(recipes.map(\.name), ["Porridge"], "The recipe keeps its own name.")
        XCTAssertEqual(recipes.first?.ingredients.map(\.name), ["Oat drink", "Oats"],
                       "AC-10: renaming a product changes its name in every recipe at once; other ingredients stay.")
        XCTAssertEqual(recipes.first?.ingredients.first?.brand, "Oatly")
        XCTAssertEqual(recipes.first?.ingredients.map(\.grams), [300, 60], "A rename never changes the amounts of a recipe.")
    }

    func test_rename_byTheOldFoodsSlashIdReference_isTheSameRename() async throws {
        let data = try await makeData()
        let id = try await seed(in: data)

        try await FoodRepository(data: data).applyIdentityEdit(foodIdPath: "foods/\(id)", name: "Oat drink", brand: nil, uid: uid)

        let library = await data.value(.libraryFoods)
        XCTAssertEqual(library.map(\.name), ["Oat drink"], "Plan, Taken: a reference that arrives as foods/<id> is read too.")
        XCTAssertNil(library.first?.brand, "Clearing the brand removes it.")
        let first = try await entries(on: "2026-12-20", in: data)
        XCTAssertEqual(first.map(\.name), ["Oat drink"])
        XCTAssertEqual(first.map(\.brand), [nil], "A cleared brand is cleared on past rows too.")
    }

    func test_renameInTheEntryEditor_reachesTheProductAndItsOtherEntries() async throws {
        let data = try await makeData()
        let id = try await seed(in: data)
        let edited = try await unwrapped(entries(on: "2026-12-20", in: data).first?.id)

        try await DiaryRepository(data: data).updateEntry(
            id: edited,
            meal: .lunch,
            grams: 250,
            cachedMacros: CachedMacros(kcal: 115, p: 2.5, f: 3.75, c: 16.75),
            name: "Oat drink",
            brand: "Oatly",
            uid: uid
        )

        let first = try await entries(on: "2026-12-20", in: data)
        let second = try await entries(on: "2026-12-21", in: data)
        XCTAssertEqual(first.map(\.meal), [.lunch], "CLAUDE.md: a row tap edits amount, meal, name and brand.")
        XCTAssertEqual(first.map(\.grams), [250])
        XCTAssertEqual(first.map(\.cachedMacros), [CachedMacros(kcal: 115, p: 2.5, f: 3.75, c: 16.75)],
                       "The edited entry takes the numbers of its new amount: 250 g of 46 kcal is 115 kcal.")
        XCTAssertEqual(second.map(\.name), ["Oat drink"], "CLAUDE.md: name edits propagate to every entry of that product.")
        XCTAssertEqual(second.map(\.cachedMacros), [evening], "The other entry keeps its own amount and numbers.")
        let library = await data.value(.libraryFoods)
        XCTAssertEqual(library.first { $0.id == id }?.name, "Oat drink", "CLAUDE.md: name edits propagate to the Food.")
    }

    func test_rename_leavesOtherProductsAlone() async throws {
        let data = try await makeData()
        let id = try await seed(in: data)
        let foods = FoodRepository(data: data)
        let other = try await foods.saveCustomFood(.makeMock(name: "Rye bread", brand: "Kyivkhlib"), uid: uid)
        try await foods.commitCart(
            items: [.library(other, grams: 40, logged: CachedMacros(kcal: 100, p: 4, f: 2, c: 16), day: "2026-12-20")],
            uid: uid
        )

        try await foods.applyIdentityEdit(foodIdPath: id, name: "Oat drink", brand: "Oatly", uid: uid)

        let names = try await entries(on: "2026-12-20", in: data).compactMap(\.name).sorted()
        XCTAssertEqual(names, ["Oat drink", "Rye bread"], "Only the entries of the renamed product change.")
    }
}
