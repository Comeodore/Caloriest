import CaloriestStore
import XCTest
@testable import Caloriest

@MainActor
final class ProductServingTests: LocalStoreTestCase {

    private let yoghurt = CachedMacros(kcal: 60, p: 4, f: 2, c: 6)
    private let cup = CachedMacros(kcal: 90, p: 6, f: 3, c: 9)

    private func seed(servingG: Double? = nil, in data: LocalData) async throws -> String {
        let foods = FoodRepository(data: data)
        let id = try await foods.saveCustomFood(
            .makeMock(name: "Yoghurt", per100g: yoghurt, defaultServingG: servingG),
            uid: uid
        )
        try await foods.commitCart(items: [.library(id, grams: 150, logged: cup, day: "2026-12-20")], uid: uid)
        return id
    }

    private func serving(of id: String, in data: LocalData) async throws -> Double? {
        try await FoodRepository(data: data).fetchFood(foodIdPath: id, uid: uid)?.defaultServingG
    }

    func test_newProductWithNonPositiveServing_hasNone() async throws {
        let data = try await makeData()
        let id = try await seed(servingG: 0, in: data)

        let stored = try await serving(of: id, in: data)

        XCTAssertNil(stored, "Stored values ≤0 read as 'no portion'.")
    }

    func test_updateDefaultServing_toNil_clearsIt() async throws {
        let data = try await makeData()
        let id = try await seed(servingG: 125, in: data)

        try await FoodRepository(data: data).updateDefaultServing(foodIdPath: id, grams: nil, uid: uid)

        let stored = try await serving(of: id, in: data)
        XCTAssertNil(stored, "Clearing removes the serving; it never persists 0.")
    }

    func test_servingEditedOnTheAmountScreen_isSavedAfterTheAdd() async throws {
        let data = try await makeData()
        let id = try await seed(in: data)
        let own = SelectedFood.makeMockOwnLibrary(foodId: id, name: "Yoghurt", per100g: yoghurt, defaultServingG: nil)
        let item = CartItem.food(own)
        let cart = CartCommitViewModel(
            items: [item],
            meal: .lunch,
            day: CalendarDay(year: 2026, month: 12, day: 21),
            foodRepository: FoodRepository(data: data)
        )
        cart.setGrams(item, 200)
        cart.setPortionText(item, raw: "125")

        let saved = await cart.commit(uid: uid)
        await cart.portionPersistTask?.value

        XCTAssertTrue(saved)
        let stored = try await serving(of: id, in: data)
        XCTAssertEqual(stored, 125, "A serving the user typed on the amount screen is written to the product after the add.")
        let earlier = try await entries(on: "2026-12-20", in: data)
        XCTAssertEqual(earlier.map(\.grams), [150], "The serving write never changes past entries.")
    }
}
