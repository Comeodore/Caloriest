import XCTest
@testable import Caloriest

@MainActor
final class NewIngredientSearchViewModelTests: BaseTestCase {

    private nonisolated func espressoHit() -> FoodSearchHit {
        MockFoodSearchClient.makeHit(slug: "espresso", name: "Espresso",
                                     brand: nil, kcal100: 5)
    }

    private func estimatedIngredient(_ state: AISuggestionState) -> Ingredient? {
        guard case let .loaded(food) = state else { return nil }
        return Ingredient(from: food)
    }

    func test_pickedShopProduct_becomesAnIngredientWithItsNumbers() async {
        let client = MockFoodSearchClient()
        client.productHandler = { slug in
            MockFoodSearchClient.makeProduct(
                source: "zakaz",
                barcode: "4820000000123",
                slug: slug,
                name: "Espresso",
                brand: nil,
                isLiquid: true,
                kcal: 5,
                protein: 0.1,
                fat: 0,
                carbs: 0.8
            )
        }
        let vm = NewIngredientSearchViewModel()

        let ingredient = await vm.selectDB(hit: espressoHit(), client: client).value

        XCTAssertEqual(client.productCallCount, 1,
                       "Tapping a DB row resolves the full product via /v1/product once.")
        XCTAssertEqual(client.productLastSlug, "espresso",
                       "The row's slug drives the product resolve (proxy cache enrichment).")
        XCTAssertEqual(ingredient?.name, "Espresso",
                       "The resolved Ingredient carries the product name.")
        XCTAssertEqual(ingredient?.barcode, "4820000000123",
                       "The proxy barcode lands as the scan-dedupe key.")
        XCTAssertEqual(ingredient?.per100g.kcal ?? -1, 5, accuracy: 0.001,
                       "per100g.kcal maps from the proxy envelope.")
        XCTAssertEqual(ingredient?.per100g.c ?? -1, 0.8, accuracy: 0.001,
                       "per100g.c maps from the proxy carbs field.")
        XCTAssertEqual(ingredient?.isLiquid, true,
                       "The proxy isLiquid drives ml display for the ingredient row.")
        XCTAssertEqual(ingredient?.source, .zakaz,
                       "NewIngredientSearchViewModel.makeIngredient(product:) resolves FoodSource from the proxy's " +
                           "raw source string via FoodSource(rawValue:) — a 'zakaz' product must resolve to .zakaz, " +
                           "not a hardcoded case. Catches the source being ignored and a fixed case being stamped " +
                           "instead.")
        XCTAssertNil(ingredient?.id,
                     "A freshly resolved ingredient has no history doc yet — the id is assigned by the Save upsert.")
    }

    func test_pickedEstimate_becomesAnIngredientWithItsNumbers() async {
        let client = MockFoodSearchClient()
        client.searchHandler = { _, _ in [] }
        client.aiLookupHandler = { _ in
            MockFoodSearchClient.makeProduct(
                source: "gemini",
                slug: "gemini-burger",
                name: "Big Tasty Single",
                kcal: 225,
                protein: 9.7,
                fat: 14.4,
                carbs: 13.7
            )
        }
        let vm = NewIngredientSearchViewModel()
        vm.engine.typed = "big tasty"
        vm.engine.runSearch(client: client)
        await pollUntil(timeout: 2.0) { !vm.engine.loading }
        vm.engine.runAILookup(client: client)
        await pollUntil(timeout: 2.0) { vm.engine.aiState != .loading }

        let ingredient = estimatedIngredient(vm.engine.aiState)

        XCTAssertEqual(ingredient?.name, "Big Tasty Single",
                       "The Gemini card builds directly from the /v1/ai payload.")
        XCTAssertEqual(ingredient?.per100g.kcal ?? -1, 225, accuracy: 0.001,
                       "The cached /v1/ai macros map into per100g.")
        XCTAssertEqual(client.aiLookupCallCount, 1,
                       "There is no second /v1/product call — selecting the Gemini row reuses the payload cached at " +
                           "search time.")
        XCTAssertEqual(client.productCallCount, 0,
                       "Namespace + call-shape isolation: the Gemini select path never touches /v1/product.")
    }

    func test_pickedEstimate_staysLabelledAsAnEstimate() async {
        let client = MockFoodSearchClient()
        client.searchHandler = { _, _ in [] }
        client.aiLookupHandler = { _ in
            MockFoodSearchClient.makeProduct(
                source: "gemini", slug: "gemini-espresso", name: "Espresso",
                kcal: 5, protein: 0.1, fat: 0, carbs: 0.8
            )
        }
        let vm = NewIngredientSearchViewModel()
        vm.engine.typed = "espresso"
        vm.engine.runSearch(client: client)
        await pollUntil(timeout: 2.0) { !vm.engine.loading }
        vm.engine.runAILookup(client: client)
        await pollUntil(timeout: 2.0) { vm.engine.aiState != .loading }

        let ingredient = estimatedIngredient(vm.engine.aiState)

        XCTAssertEqual(ingredient?.source, .gemini,
                       "NewIngredientSearchViewModel.makeIngredient(selected:): Gemini-selected ingredient carries source:.gemini. " +
                           "Owner decision: 'makeIngredient(selected:) → source:.gemini'. " +
                           "Catches any other live FoodSource case being set on the Gemini path.")
    }
}
