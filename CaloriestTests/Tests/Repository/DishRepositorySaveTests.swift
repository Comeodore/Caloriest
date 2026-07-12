import XCTest
@testable import Caloriest

@MainActor
final class DishRepositorySaveTests: BaseTestCase {

    private func makeDish(ingredients: [DishIngredient]) -> Dish {
        Dish.makeMock(ingredients: ingredients)
    }

    func test_saveDish_unmatchedIngredientWithSource_createsHistoryDoc_expectedFromSpec() async throws {
        let mock = MockDishRepository()
        let dish = makeDish(ingredients: [
            DishIngredient.makeMock(name: "New Salmon", brand: nil, source: .zakaz)
        ])

        _ = try await mock.saveDishUpsertingIngredients(dish: dish, history: [], uid: "uid-1")

        XCTAssertEqual(mock.saveDishHistoryCreatedIngredients.map(\.name), ["New Salmon"],
                       "docs/decisions/food-data-source.md rev 2.3: DishRepository.saveDish history-doc creation " +
                           "for an unmatched ingredient carrying a real source must create the history doc. " +
                           "Catches the source-bearing ingredient being skipped alongside nil-source ones.")
        XCTAssertEqual(mock.saveDishHistoryCreatedIngredients.first?.source, .zakaz,
                       "The created history doc must carry ingredient.source verbatim, not a hardcoded case.")
        XCTAssertTrue(mock.saveDishHistorySkippedIngredientNames.isEmpty,
                      "A source-bearing ingredient must never appear in the skipped-for-missing-source list.")
    }

    func test_saveDish_unmatchedIngredientWithNilSource_skipsHistoryDoc_dishStillSaves_expectedFromSpec() async throws {
        let mock = MockDishRepository()
        let dish = makeDish(ingredients: [
            DishIngredient.makeMock(name: "Legacy Ingredient", brand: nil, source: nil)
        ])

        let dishId = try await mock.saveDishUpsertingIngredients(dish: dish, history: [], uid: "uid-1")

        XCTAssertTrue(mock.saveDishHistoryCreatedIngredients.isEmpty,
                      "CLAUDE.md §6 (updated): an unmatched ingredient with a nil source must NOT produce a " +
                          "history doc — there is nothing honest to attribute it to. Catches a nil source " +
                          "silently defaulting to some live case and still creating a doc.")
        XCTAssertEqual(mock.saveDishHistorySkippedIngredientNames, ["Legacy Ingredient"],
                       "The skip is recorded (mirrors the production DishRepository .warning log) rather than " +
                           "silently dropped without a trace.")
        XCTAssertFalse(dishId.isEmpty,
                       "docs/decisions/food-data-source.md rev 2.3: 'the dish itself still saves' — a skipped " +
                           "history doc must not fail or block the dish save. Catches the whole save aborting " +
                           "because one ingredient lacked a source.")
    }

    func test_saveDishUpsertingIngredients_matchedIngredientWithNilSource_updatesInsteadOfSkipping_expectedFromSpec() async throws {
        let mock = MockDishRepository()
        let existing = Ingredient.makeMock(id: "ing-existing", name: "Espresso", brand: nil)
        let dish = makeDish(ingredients: [
            DishIngredient.makeMock(name: "Espresso", brand: nil, source: nil)
        ])

        _ = try await mock.saveDishUpsertingIngredients(dish: dish, history: [existing], uid: "uid-1")

        XCTAssertEqual(mock.saveDishHistoryUpdatedCount, 1,
                       "DishRepository.saveDish: an ingredient matching an EXISTING history doc is refreshed via " +
                           "updateData regardless of its own (possibly nil) source — the missing-source guard only " +
                           "applies to the CREATE branch. Catches a matched-but-nil-source ingredient being wrongly " +
                           "routed into the skip branch instead of the update branch.")
        XCTAssertTrue(mock.saveDishHistorySkippedIngredientNames.isEmpty,
                      "A matched ingredient must never appear in the skipped-for-missing-source list, even when " +
                          "its own source is nil.")
        XCTAssertTrue(mock.saveDishHistoryCreatedIngredients.isEmpty,
                      "A matched ingredient must never be treated as a new history doc.")
    }

    func test_saveDishUpsertingIngredients_mixedSourcedAndUnsourcedIngredients_onlySourcedOneCreated_expectedFromSpec() async throws {
        let mock = MockDishRepository()
        let dish = makeDish(ingredients: [
            DishIngredient.makeMock(name: "Sourced Ingredient", brand: nil, source: .off),
            DishIngredient.makeMock(name: "Unsourced Ingredient", brand: nil, source: nil)
        ])

        _ = try await mock.saveDishUpsertingIngredients(dish: dish, history: [], uid: "uid-1")

        XCTAssertEqual(mock.saveDishHistoryCreatedIngredients.map(\.name), ["Sourced Ingredient"],
                       "Only the ingredient carrying a source produces a history doc. " +
                           "Catches both ingredients being created (guard not applied) or both being skipped " +
                           "(guard applied too broadly).")
        XCTAssertEqual(mock.saveDishHistorySkippedIngredientNames, ["Unsourced Ingredient"],
                       "The nil-source ingredient, and only that one, is recorded as skipped.")
    }
}
