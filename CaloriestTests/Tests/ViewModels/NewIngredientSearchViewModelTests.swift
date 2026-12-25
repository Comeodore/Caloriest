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

    func test_runAILookup_inFlight_doesNotAffectAlreadyRenderedTKResults() async {
        let client = MockFoodSearchClient()
        client.searchHandler = { _, _ in [self.espressoHit()] }
        client.aiLookupHandler = { _ in
            try await Task.sleep(for: .milliseconds(300))
            return MockFoodSearchClient.makeProduct(slug: "gemini-espresso")
        }
        let vm = NewIngredientSearchViewModel()
        vm.engine.typed = "espresso"

        vm.engine.runSearch(client: client)
        await pollUntil(timeout: 2.0) { !vm.engine.loading }

        XCTAssertEqual(vm.engine.results.count, 1,
                       "CLAUDE.md §7.2.1 (reused machinery per recipes.md §5.3): 'the TK list renders immediately' " +
                           "— independent of the (not yet triggered) Gemini lookup.")

        vm.engine.runAILookup(client: client)

        XCTAssertEqual(vm.engine.aiState, .loading,
                       "The Gemini section flips to .loading once explicitly triggered.")
        XCTAssertEqual(vm.engine.results.count, 1,
                       "The already-rendered TK list is untouched while the explicitly-triggered Gemini lookup " +
                           "is in flight.")

        await pollUntil(timeout: 2.0) { vm.engine.aiState != .loading }
    }

    func test_runAILookup_foundFalseProduct_setsAIStateNotFound_expectedFromSpec() async {
        let client = MockFoodSearchClient()
        client.searchHandler = { _, _ in [] }
        client.aiLookupHandler = { _ in
            MockFoodSearchClient.makeProduct(found: false, source: "gemini", slug: "gemini-ghost", name: "Ghost Product", kcal: 150)
        }
        let vm = NewIngredientSearchViewModel()
        vm.engine.typed = "ghost query"

        vm.engine.runSearch(client: client)
        await pollUntil(timeout: 2.0) { !vm.engine.loading }
        vm.engine.runAILookup(client: client)
        await pollUntil(timeout: 2.0) { vm.engine.aiState != .loading }

        XCTAssertEqual(vm.engine.aiState, .notFound,
                       "FoodSearchEngine.executeAILookup: NewIngredientSearchViewModel builds its engine with " +
                           "aiRequiresFound: true, preserving the pre-refactor ingredient-search guard " +
                           "`guard let product, product.found`. A found:false product handed back directly by a " +
                           "mock client (bypassing FoodSearchClient.aiLookup's own found:false→nil mapping) must " +
                           "still resolve to the not-found terminal state, not .loaded/.failed. Catches the " +
                           "`!aiRequiresFound || product.found` guard being dropped, or its aiRequiresFound half " +
                           "flipped/removed, which would let the ingredient path wrongly accept an unfound AI " +
                           "product.")
    }

    func test_selectDB_mapsProductToIngredient_zakazSourceAndMacros_perSpec3() async {
        let client = MockFoodSearchClient()
        client.productHandler = { slug in
            MockFoodSearchClient.makeProduct(
                source: "zakaz",
                barcode: "4820000000123",
                slug: slug,
                name: "Espresso",
                brand: nil,
                isLiquid: true,
                emoji: "☕️",
                kcal: 5,
                protein: 0.1,
                fat: 0,
                carbs: 0.8
            )
        }
        let vm = NewIngredientSearchViewModel()

        let ingredient = await vm.selectDB(hit: espressoHit(), client: client).value

        XCTAssertEqual(client.productCallCount, 1,
                       "recipes.md §5.3: tapping a DB row resolves the full product via /v1/product once.")
        XCTAssertEqual(client.productLastSlug, "espresso",
                       "The row's slug drives the product resolve (proxy cache enrichment).")
        XCTAssertEqual(ingredient?.name, "Espresso",
                       "recipes.md §3: the resolved Ingredient carries the product name.")
        XCTAssertEqual(ingredient?.barcode, "4820000000123",
                       "recipes.md §3: the proxy barcode lands as the scan-dedupe key.")
        XCTAssertEqual(ingredient?.per100g.kcal ?? -1, 5, accuracy: 0.001,
                       "recipes.md §3: per100g.kcal maps from the proxy envelope.")
        XCTAssertEqual(ingredient?.per100g.c ?? -1, 0.8, accuracy: 0.001,
                       "recipes.md §3: per100g.c maps from the proxy carbs field.")
        XCTAssertEqual(ingredient?.isLiquid, true,
                       "recipes.md §3: the proxy isLiquid drives ml display for the ingredient row.")
        XCTAssertEqual(ingredient?.source, .zakaz,
                       "CLAUDE.md §6 (updated): NewIngredientSearchViewModel.makeIngredient(product:) resolves " +
                           "FoodSource from the proxy's raw source string via FoodSource(rawValue:) — a 'zakaz' " +
                           "product must resolve to .zakaz, not a hardcoded case. " +
                           "Catches the source being ignored and a fixed case being stamped instead.")
        XCTAssertNil(ingredient?.id,
                     "A freshly resolved ingredient has no history doc yet — the id is assigned by the Save upsert.")
    }

    func test_selectDB_imageURL_passesThroughFromProduct_perImageWiringSpec() async throws {
        let client = MockFoodSearchClient()
        client.productHandler = { slug in
            MockFoodSearchClient.makeProduct(
                source: "zakaz",
                slug: slug,
                name: "Espresso",
                brand: nil,
                imageURL: "https://caloriest-api.comeodore.services/v1/image/espresso",
                kcal: 5
            )
        }
        let vm = NewIngredientSearchViewModel()

        let selected = await vm.selectDB(hit: espressoHit(), client: client).value
        let ingredient = try XCTUnwrap(selected)

        XCTAssertEqual(
            ingredient.imageURL,
            "https://caloriest-api.comeodore.services/v1/image/espresso",
            "Task spec (image wiring): NewIngredientSearchViewModel.makeIngredient(product:) must pass " +
                "product.imageURL straight through to Ingredient.imageURL, mirroring emoji. " +
                "Catches: the field being dropped when resolving a DB-search pick."
        )
    }

    func test_selectDB_foundFalseProduct_returnsNil_honestMiss() async {
        let client = MockFoodSearchClient()
        client.productHandler = { slug in MockFoodSearchClient.makeNotFoundProduct(slug: slug) }
        let vm = NewIngredientSearchViewModel()

        let ingredient = await vm.selectDB(hit: espressoHit(), client: client).value

        XCTAssertNil(ingredient,
                     "CLAUDE.md §7.2.5: 'found:false is honest' — a macro-less product must never become a " +
                         "0-kcal ingredient row.")
    }

    func test_selectGemini_usesCachedPayload_noSecondClientCall_perSpec7_2_1() async {
        let client = MockFoodSearchClient()
        client.searchHandler = { _, _ in [] }
        client.aiLookupHandler = { _ in
            MockFoodSearchClient.makeProduct(
                source: "gemini",
                slug: "gemini-burger",
                name: "Big Tasty Single",
                emoji: "🍔",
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
                       "CLAUDE.md §7.2.1 (reused per recipes.md §5.3): the Gemini card 'builds directly from the " +
                           "/v1/ai payload'.")
        XCTAssertEqual(ingredient?.emoji, "🍔",
                       "recipes.md §3: the Gemini-supplied emoji lands on the ingredient.")
        XCTAssertEqual(ingredient?.per100g.kcal ?? -1, 225, accuracy: 0.001,
                       "The cached /v1/ai macros map into per100g.")
        XCTAssertEqual(client.aiLookupCallCount, 1,
                       "CLAUDE.md §7.2.1: 'no second /v1/product call' — selecting the Gemini row reuses the " +
                           "payload cached at search time.")
        XCTAssertEqual(client.productCallCount, 0,
                       "Namespace + call-shape isolation: the Gemini select path never touches /v1/product.")
    }

    func test_selectGemini_imageURL_stillNilForGeminiPath_perImageWiringSpec() async {
        let client = MockFoodSearchClient()
        client.searchHandler = { _, _ in [] }
        client.aiLookupHandler = { _ in
            MockFoodSearchClient.makeProduct(
                source: "gemini",
                slug: "gemini-burger",
                name: "Big Tasty Single",
                imageURL: nil,
                kcal: 225
            )
        }
        let vm = NewIngredientSearchViewModel()
        vm.engine.typed = "big tasty"
        vm.engine.runSearch(client: client)
        await pollUntil(timeout: 2.0) { !vm.engine.loading }
        vm.engine.runAILookup(client: client)
        await pollUntil(timeout: 2.0) { vm.engine.aiState != .loading }

        let ingredient = estimatedIngredient(vm.engine.aiState)

        XCTAssertNil(
            ingredient?.imageURL,
            "Task spec (image wiring): 'nil for Gemini/AI products' — makeIngredient(selected:) must not " +
                "fabricate an imageURL for a Gemini-only pick that carried none. " +
                "Catches: a placeholder image URL being substituted on the AI path."
        )
    }

    func test_selectGemini_ingredientSource_isGemini() async {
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

    func test_makeIngredientFromProduct_incompletePer100g_proteinNil_returnsNil_expectedFromSpec() {
        let base = MockFoodSearchClient.makeProduct(
            source: "zakaz", slug: "test-product-incomplete", name: "Incomplete Yoghurt",
            kcal: 120, protein: 8, fat: 5, carbs: 12
        )
        let product = FoodProduct(
            found: base.found, cached: base.cached, source: base.source, barcode: base.barcode,
            slug: base.slug, name: base.name, brand: base.brand, isLiquid: base.isLiquid,
            defaultServingG: base.defaultServingG, servingName: base.servingName, emoji: base.emoji,
            imageURL: base.imageURL,
            per100g: ProxyMacros(kcal: base.per100g.kcal, protein: nil, fat: base.per100g.fat, carbs: base.per100g.carbs)
        )

        let ingredient = NewIngredientSearchViewModel.makeIngredient(
            product: product, fallbackName: "Fallback", fallbackIsLiquid: nil
        )

        XCTAssertNil(ingredient,
                     "CLAUDE.md honest-numbers rule: ProxyMacros.complete requires ALL FOUR per100g fields " +
                         "non-nil — a product missing protein must be dropped, never promoted into an Ingredient " +
                         "with a fabricated 0g protein. " +
                         "Mutant: a guard that only checks kcal (or ignores protein) would let this through.")
    }

    func test_makeIngredientFromProduct_completePer100gIncludingZeros_neverZeroSubstituted_expectedFromSpec() throws {
        let product = MockFoodSearchClient.makeProduct(
            source: "zakaz", slug: "zero-macro-ingredient", name: "Zero Macro Ingredient",
            kcal: 41, protein: 0, fat: 0, carbs: 10.1
        )

        let ingredient = try XCTUnwrap(
            NewIngredientSearchViewModel.makeIngredient(
                product: product, fallbackName: "Fallback", fallbackIsLiquid: nil
            ),
            "CLAUDE.md honest-numbers rule: legitimate zero macros (protein=0, fat=0) are COMPLETE data, not " +
                "missing data — makeIngredient(product:) must still return a non-nil Ingredient."
        )

        XCTAssertEqual(ingredient.per100g.kcal, 41, accuracy: 0.001, "The exact kcal value must survive untouched.")
        XCTAssertEqual(ingredient.per100g.p, 0, accuracy: 0.001,
                       "The genuine zero protein value must survive untouched, never dropped as if missing.")
        XCTAssertEqual(ingredient.per100g.f, 0, accuracy: 0.001, "The genuine zero fat value must survive untouched.")
        XCTAssertEqual(ingredient.per100g.c, 10.1, accuracy: 0.001,
                       "The exact carbs value must survive untouched — catches a field-swap or truncation mutant.")
    }
}
