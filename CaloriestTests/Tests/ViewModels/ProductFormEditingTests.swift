import XCTest
@testable import Caloriest

@MainActor
final class ProductFormEditingTests: BaseTestCase {

    private let repository = MockFoodRepository()

    override func setUpWithError() throws {
        try super.setUpWithError()
        continueAfterFailure = true
    }

    private func form(_ food: Food) -> ProductFormViewModel {
        ProductFormViewModel(editing: food, foodId: "f1", foodRepository: repository)
    }

    private var granola: Food {
        .makeMock(
            id: "f1", name: "Granola", brand: "Axa", per100g: CachedMacros(kcal: 433.33, p: 9.87, f: 15.04, c: 61.2),
            defaultServingG: 45.25, source: .silpo
        )
    }

    func test_newName_changesNothingElse_andAsksNothing() async throws {
        let form = form(granola)
        XCTAssertFalse(form.hasUnsavedWork)
        form.details.name = "Crunchy granola"
        XCTAssertFalse(form.asksAboutPastEntries)
        let saved = await form.save(uid: "u")

        let call = try XCTUnwrap(repository.updateProductCalls.first)
        XCTAssertNotNil(saved)
        XCTAssertEqual(repository.saveCustomFoodCallCount, 0)
        XCTAssertEqual(call.foodIdPath, "foods/f1")
        XCTAssertFalse(call.updatesPastEntries)
        XCTAssertEqual(call.edit, ProductEdit(
            name: "Crunchy granola", brand: "Axa", isLiquid: false, per100g: granola.per100g, defaultServingG: 45.25
        ))
    }

    func test_newCalories_askAboutPastEntries_andKeepTheOtherNumbers() async throws {
        let form = form(granola)
        form.numbers.kcal = "450"
        XCTAssertTrue(form.asksAboutPastEntries)
        _ = await form.save(uid: "u", updatesPastEntries: true)

        let call = try XCTUnwrap(repository.updateProductCalls.first)
        XCTAssertTrue(call.updatesPastEntries)
        XCTAssertEqual(call.edit.per100g, CachedMacros(kcal: 450, p: 9.87, f: 15.04, c: 61.2))
    }

    func test_solidToLiquid_asksAboutPastEntries() {
        let form = form(granola)
        form.details.isLiquid = true
        XCTAssertTrue(form.asksAboutPastEntries)
    }

    func test_lookingAtTheServing_changesNothing() async throws {
        let form = form(granola)
        form.setBasis(.serving)
        XCTAssertEqual(form.details.servingSize, "45.3")
        XCTAssertEqual(form.numbers.kcal, "196.1")
        XCTAssertFalse(form.hasUnsavedWork)
        XCTAssertFalse(form.asksAboutPastEntries)
        _ = await form.save(uid: "u")
        XCTAssertEqual(repository.updateProductCalls.first?.edit.defaultServingG, 45.25)
    }

    func test_unknownMacros_areEmpty_notZero() {
        let form = form(.makeMock(per100g: CachedMacros(kcal: 250, p: 0, f: 0, c: 0)))
        XCTAssertEqual(form.numbers, .init(kcal: "250", protein: "", fat: "", carbs: ""))
        XCTAssertFalse(form.hasUnsavedWork)
    }

    func test_unlikelyNumbersOfAShop_areNotQuestionedForANewName() {
        let form = form(.makeMock(per100g: CachedMacros(kcal: 950, p: 0, f: 100, c: 0)))
        form.details.name = "Oil"
        XCTAssertNil(form.doubt)
        form.numbers.kcal = "960"
        XCTAssertNotNil(form.doubt)
    }

    func test_editedProduct_isRefreshedInTheSelection_withItsLastAmount() async throws {
        let form = form(granola)
        form.numbers.kcal = "450"
        let result = await form.save(uid: "u")
        let saved = try XCTUnwrap(result)
        let picked = CartItem.food(.makeMockOwnLibrary(foodId: "f1", lastLoggedGrams: 65))
        let other = CartItem.food(.makeMockOwnLibrary(foodId: "f2"))
        let refreshed = saved.refreshing([picked, other])
        XCTAssertEqual(refreshed.map(\.id), [picked.id, other.id])
        XCTAssertEqual(refreshed[0].per100g.kcal, 450)
        XCTAssertEqual(refreshed[0].defaultGrams, 65)
        XCTAssertEqual(refreshed[1], other)
    }
}
