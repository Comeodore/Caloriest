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
        try await DishRepository(data: data).saveDishUpsertingIngredients(
            dish: .makeMock(id: nil, name: "Porridge", ingredients: [
                .makeMock(ingredientId: id, name: "Oat milk", brand: "Alpro", grams: 300, per100g: oatMilk, source: .userCreated),
                .makeMock(ingredientId: nil, name: "Oats", grams: 60, per100g: oats, source: .userCreated)
            ]),
            history: [],
            uid: uid
        )
        return id
    }

    func test_renameInTheEntryEditor_reachesTheProductAndItsOtherEntries() async throws {
        let data = try await makeData()
        let id = try await seed(in: data)
        let waiting = await data.value(.unsentChanges)
        let editor = try await EditEntryViewModel(
            entry: unwrapped(entries(on: "2026-12-20", in: data).first),
            diaryRepository: DiaryRepository(data: data),
            foodRepository: FoodRepository(data: data)
        )
        editor.meal = .lunch
        editor.setGramsFromText(250)
        editor.name = "Oat drink"
        editor.brand = "Oatly"

        let isSaved = await editor.commit(uid: uid)

        XCTAssertTrue(isSaved)
        let unsent = await data.value(.unsentChanges)
        XCTAssertEqual(unsent, waiting + 1, "The amount and the name are one change.")
        let first = try await entries(on: "2026-12-20", in: data)
        let second = try await entries(on: "2026-12-21", in: data)
        XCTAssertEqual(first.map(\.meal), [.lunch], "A row tap edits amount, meal, name and brand.")
        XCTAssertEqual(first.map(\.grams), [250])
        XCTAssertEqual(first.map(\.cachedMacros), [CachedMacros(kcal: 115, p: 2.5, f: 3.75, c: 16.75)],
                       "The edited entry takes the numbers of its new amount: 250 g of 46 kcal is 115 kcal.")
        XCTAssertEqual(second.map(\.name), ["Oat drink"], "Name edits propagate to every entry of that product.")
        XCTAssertEqual(second.map(\.brand), ["Oatly"])
        XCTAssertEqual(second.map(\.cachedMacros), [evening], "The other entry keeps its own amount and numbers.")
        let library = await data.value(.libraryFoods)
        XCTAssertEqual(library.first { $0.id == id }?.name, "Oat drink", "Name edits propagate to the Food.")
    }
}
