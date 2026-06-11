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

    func test_filtered_emptyQuery_returnsAllAvailable_inHistoryOrder() {
        let vm = IngredientSelectionViewModel()
        let history = sheetPanHistory()
        let result = vm.filtered(history: history, draftRows: [])
        XCTAssertEqual(result.map(\.name), ["Chicken Thigh Raw", "Yellow Onion", "Cream 20%"],
                       "recipes.md §5.3: the list shows history ingredients in lastUsedAt order; an empty filter hides nothing.")
    }

    func test_filtered_caseAndWhitespaceInsensitiveNameMatch_perSpec5_3LocalFilter() {
        let vm = IngredientSelectionViewModel()
        vm.query = "  cHiCkEn   THIGH "
        let result = vm.filtered(history: sheetPanHistory(), draftRows: [])
        XCTAssertEqual(result.map(\.name), ["Chicken Thigh Raw"],
                       "recipes.md §5.3: the level-1 search is a live client-side filter — case and whitespace runs " +
                           "must not affect matching.")
    }

    func test_filtered_matchesBrandToo() {
        let vm = IngredientSelectionViewModel()
        vm.query = "mockdairy"
        let result = vm.filtered(history: sheetPanHistory(), draftRows: [])
        XCTAssertEqual(result.map(\.name), ["Cream 20%"],
                       "recipes.md §5.3: rows show 'name (+ brand subline)' — the filter matches the brand as well.")
    }

    func test_filtered_noMatch_returnsEmpty_filterNoMatchDiscriminator() {
        let vm = IngredientSelectionViewModel()
        vm.query = "zucchini"
        let history = sheetPanHistory()
        XCTAssertTrue(vm.filtered(history: history, draftRows: []).isEmpty,
                      "recipes.md §5.3 empty states: 'filter no-match' — history is non-empty, available is non-empty, " +
                          "but the filter result is empty.")
        XCTAssertFalse(vm.available(history: history, draftRows: []).isEmpty,
                       "The no-match discriminator requires available to stay non-empty (vs all-in-recipe).")
    }

    func test_toggle_multiSelect_accumulatesAndUntoggles() {
        let vm = IngredientSelectionViewModel()
        let history = sheetPanHistory()
        XCTAssertFalse(vm.hasSelection,
                       "PROTOTYPE_SPEC.md selection: header CTA Add is 'disabled at zero' — fresh page has no selection.")
        vm.toggle(history[0])
        vm.toggle(history[2])
        XCTAssertTrue(vm.isSelected(history[0]),
                      "recipes.md §5.3: tapping rows toggles selection on.")
        XCTAssertTrue(vm.isSelected(history[2]),
                      "recipes.md §5.3: multi-select accumulates across rows.")
        XCTAssertEqual(vm.selectedIngredients(history: history, draftRows: []).map(\.name),
                       ["Chicken Thigh Raw", "Cream 20%"],
                       "recipes.md §5.3: 'Add appends ALL selected ingredients' in history order.")
        vm.toggle(history[0])
        XCTAssertFalse(vm.isSelected(history[0]),
                       "recipes.md §5.3: tapping a selected row untoggles it.")
        XCTAssertTrue(vm.hasSelection,
                      "One ingredient remains selected after the untoggle.")
    }

    func test_available_excludesDraftMembers_perSpec5_3NoDuplicatesByConstruction() {
        let vm = IngredientSelectionViewModel()
        let history = sheetPanHistory()
        let rows = draftRows(with: [history[0]])
        let available = vm.available(history: history, draftRows: rows)
        XCTAssertEqual(available.map(\.name), ["Yellow Onion", "Cream 20%"],
                       "recipes.md §5.3: 'Already-in-the-recipe ingredients are EXCLUDED from the list … duplicates " +
                           "are impossible by construction'.")
    }

    func test_filtered_excludesDraftMembers_evenWhenFilterMatchesThem_perSpec5_3() {
        let vm = IngredientSelectionViewModel()
        let history = sheetPanHistory()
        let rows = draftRows(with: [history[0]])
        vm.query = "chicken"
        XCTAssertTrue(vm.filtered(history: history, draftRows: rows).isEmpty,
                      "recipes.md §5.3: draft members 'don't render at all, INCLUDING in filter results' — filtering " +
                          "for an in-recipe ingredient must not resurrect it.")
    }

    func test_selectedIngredients_dropsSelectionThatBecameDraftMember() {
        let vm = IngredientSelectionViewModel()
        let history = sheetPanHistory()
        vm.toggle(history[0])
        vm.toggle(history[1])
        let rows = draftRows(with: [history[0]])
        XCTAssertEqual(vm.selectedIngredients(history: history, draftRows: rows).map(\.name),
                       ["Yellow Onion"],
                       "recipes.md §5.3: a selection that is meanwhile in the draft must not be appended a second " +
                           "time — exclusion applies to the Add payload too.")
    }

    func test_emptyStateDiscriminators_emptyHistory_vs_allInRecipe_perSpec5_3() {
        let vm = IngredientSelectionViewModel()
        let history = sheetPanHistory()
        XCTAssertTrue(vm.available(history: [], draftRows: []).isEmpty,
                      "recipes.md §5.3 empty states: 'empty history' — nothing here yet.")
        let allRows = draftRows(with: history)
        XCTAssertTrue(vm.available(history: history, draftRows: allRows).isEmpty,
                      "recipes.md §5.3 empty states: 'everything-already-added' — history non-empty but every " +
                          "ingredient is in this recipe.")
    }

    func test_clearQuery_resetsFilterText() {
        let vm = IngredientSelectionViewModel()
        vm.query = "chicken"
        vm.clearQuery()
        XCTAssertEqual(vm.query, "",
                       "The × clear affordance resets the live filter so the full history reappears.")
    }
}
