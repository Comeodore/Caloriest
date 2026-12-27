import XCTest
@testable import Caloriest

@MainActor
final class IngredientSelectionViewModelTests: BaseTestCase {

    private func sheetPanHistory() -> [Ingredient] {
        [
            Ingredient.makeMock(id: "ing-chicken", name: "Chicken Thigh Raw",
                                per100g: CachedMacros(kcal: 209, p: 17.2, f: 15.2, c: 0)),
            Ingredient.makeMock(id: "ing-onion", name: "Yellow Onion",
                                per100g: CachedMacros(kcal: 40, p: 1.1, f: 0.1, c: 9.3)),
            Ingredient.makeMock(id: "ing-cream", name: "Cream 20%", brand: "MockDairy",
                                per100g: CachedMacros(kcal: 207, p: 2.8, f: 20, c: 3.7))
        ]
    }

    private func draftRows(with ingredients: [Ingredient]) -> [RecipeDraftViewModel.Row] {
        let draft = RecipeDraftViewModel(dishRepository: MockDishRepository())
        draft.appendIngredients(ingredients)
        return draft.rows
    }

    func test_tickedIngredientThatIsAlreadyInTheRecipe_isNotAddedTwice() {
        let vm = IngredientSelectionViewModel()
        let history = sheetPanHistory()
        vm.toggle(history[0])
        vm.toggle(history[1])
        let rows = draftRows(with: [history[0]])
        XCTAssertEqual(vm.listing(history: history, foods: [], draftRows: rows).selected.map(\.name),
                       ["Yellow Onion"],
                       "A selection that is meanwhile in the draft must not be appended a second time — exclusion " +
                           "applies to the Add payload too.")
    }
}
