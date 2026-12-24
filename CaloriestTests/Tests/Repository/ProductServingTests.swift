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

    func test_newProductWithoutServing_hasNone() async throws {
        let data = try await makeData()
        let id = try await seed(in: data)

        let stored = try await serving(of: id, in: data)

        XCTAssertNil(stored, "A product saved without a serving has no serving, never 0.")
    }

    func test_newProductWithNonPositiveServing_hasNone() async throws {
        let data = try await makeData()
        let id = try await seed(servingG: 0, in: data)

        let stored = try await serving(of: id, in: data)

        XCTAssertNil(stored, "CLAUDE.md: stored values ≤0 read as 'no portion'.")
    }

    func test_updateDefaultServing_toAValue_setsIt() async throws {
        let data = try await makeData()
        let id = try await seed(in: data)

        try await FoodRepository(data: data).updateDefaultServing(foodIdPath: id, grams: 125, uid: uid)

        let stored = try await serving(of: id, in: data)
        XCTAssertEqual(stored, 125, "The 'Serving' row is the writer of the product's serving.")
        let listed = await data.value(.libraryFoods).first { $0.id == id }
        XCTAssertEqual(listed?.defaultServingG, 125, "The library row shows the same serving.")
    }

    func test_updateDefaultServing_toNil_clearsIt() async throws {
        let data = try await makeData()
        let id = try await seed(servingG: 125, in: data)

        try await FoodRepository(data: data).updateDefaultServing(foodIdPath: id, grams: nil, uid: uid)

        let stored = try await serving(of: id, in: data)
        XCTAssertNil(stored, "CLAUDE.md: clearing removes the serving; it never persists 0.")
    }

    func test_updateDefaultServing_toZeroOrLess_neverReadsBackAsAServing() async throws {
        let data = try await makeData()
        let id = try await seed(servingG: 125, in: data)
        let foods = FoodRepository(data: data)

        try await foods.updateDefaultServing(foodIdPath: id, grams: 0, uid: uid)
        let afterZero = try await serving(of: id, in: data)
        XCTAssertNil(afterZero, "0 is 'no portion', not a serving of 0 g.")

        try await foods.updateDefaultServing(foodIdPath: id, grams: 125, uid: uid)
        try await foods.updateDefaultServing(foodIdPath: id, grams: -5, uid: uid)
        let afterNegative = try await serving(of: id, in: data)
        XCTAssertNil(afterNegative, "A negative value is 'no portion'.")
    }

    func test_updateDefaultServing_neverChangesDiaryEntries() async throws {
        let data = try await makeData()
        let id = try await seed(in: data)
        let before = try await entries(on: "2026-12-20", in: data)

        try await FoodRepository(data: data).updateDefaultServing(foodIdPath: id, grams: 125, uid: uid)

        let after = try await entries(on: "2026-12-20", in: data)
        XCTAssertEqual(after.map(\.grams), [150], "CLAUDE.md: portion writes have no diary fan-out. The eaten amount stays.")
        XCTAssertEqual(after.map(\.cachedMacros), [cup], "The eaten calories stay.")
        XCTAssertEqual(after.map(\.id), before.map(\.id), "No entry is added or replaced.")
    }

    func test_updateDefaultServing_byTheOldFoodsSlashIdReference_isTheSameProduct() async throws {
        let data = try await makeData()
        let id = try await seed(in: data)

        try await FoodRepository(data: data).updateDefaultServing(foodIdPath: "foods/\(id)", grams: 125, uid: uid)

        let stored = try await serving(of: id, in: data)
        XCTAssertEqual(stored, 125, "The amount screen still names the product as foods/<id>.")
    }

    func test_updateDefaultServing_ofAProductThatIsGone_doesNotFail() async throws {
        let data = try await makeData()
        let foods = FoodRepository(data: data)
        let id = try await foods.saveCustomFood(.makeMock(name: "Yoghurt", per100g: yoghurt, defaultServingG: nil), uid: uid)
        try await foods.deleteFood(foodId: id, uid: uid)

        do {
            try await foods.updateDefaultServing(foodIdPath: id, grams: 125, uid: uid)
        } catch {
            XCTFail("CLAUDE.md: portion writes are best-effort and never fail the save they follow. Got \(error).")
        }
    }

    func test_storedOutOfRangeServing_survivesAPlainAdd() async throws {
        let data = try await makeData()
        let id = try await seed(servingG: 1500, in: data)
        let own = SelectedFood.makeMockOwnLibrary(foodId: id, name: "Yoghurt", per100g: yoghurt, defaultServingG: 1500)
        let item = CartItem.food(own)
        let cart = CartCommitViewModel(
            items: [item],
            meal: .lunch,
            day: CalendarDay(year: 2026, month: 12, day: 21),
            foodRepository: FoodRepository(data: data)
        )
        cart.setGrams(item, 200)

        let saved = await cart.commit(uid: uid)
        await cart.portionPersistTask?.value

        XCTAssertTrue(saved)
        let stored = try await serving(of: id, in: data)
        XCTAssertEqual(stored, 1500,
                       "CLAUDE.md: an untouched portion field never persists; a stored 1500 survives a plain open→Add unchanged.")
        let added = try await entries(on: "2026-12-21", in: data)
        XCTAssertEqual(added.map(\.grams), [200], "The entry itself is added.")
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

    func test_editingAnEntry_leavesTheServingAlone() async throws {
        let data = try await makeData()
        let id = try await seed(servingG: 1500, in: data)
        let entry = try await unwrapped(entries(on: "2026-12-20", in: data).first?.id)

        try await DiaryRepository(data: data).updateEntry(
            id: entry,
            meal: .breakfast,
            grams: 100,
            cachedMacros: yoghurt,
            name: "Yoghurt",
            brand: "Mock Brand",
            uid: uid
        )

        let stored = try await serving(of: id, in: data)
        XCTAssertEqual(stored, 1500, "CLAUDE.md: a stored out-of-range serving survives a plain open→Save unchanged.")
    }
}
