import XCTest
@testable import Caloriest

@MainActor
final class SearchViewModelTests: BaseTestCase {

    func test_newSearch_replacesTheOneStillRunning() async throws {
        let mock = MockFoodSearchClient()
        var callNumber = 0
        mock.searchHandler = { _, _ in
            callNumber += 1
            let current = callNumber
            if current == 1 {
                try await Task.sleep(for: .milliseconds(300))
            }
            if current == 2 {
                return [MockFoodSearchClient.makeHit(slug: "result-two", name: "Result Two")]
            }
            return []
        }
        let vm = SearchViewModel()
        vm.engine.typed = "query_one"
        vm.engine.runSearch(client: mock)
        try await Task.sleep(for: .milliseconds(50))
        vm.engine.typed = "query_two"
        vm.engine.runSearch(client: mock)
        await pollUntil(timeout: 2.0) { !vm.engine.loading }
        XCTAssertEqual(vm.engine.results.count, 1,
                       "Second runSearch cancels first in-flight task; only the second result lands")
        XCTAssertEqual(vm.engine.results.first?.name, "Result Two",
                       "The results are those of the second search, not of the cancelled first one.")
        XCTAssertEqual(vm.engine.committedQuery, "query_two",
                       "committedQuery reflects the last submitted query")
    }

    func test_pickedShopProduct_keepsItsPicture() async throws {
        let mock = MockFoodSearchClient()
        mock.productHandler = { slug in
            MockFoodSearchClient.makeProduct(
                slug: slug,
                name: "Whole Milk",
                imageURL: "https://caloriest-api.comeodore.services/v1/image/moloko-1-galichyna",
                kcal: 61
            )
        }
        let vm = SearchViewModel()
        let hit = MockFoodSearchClient.makeHit(slug: "moloko-1-galichyna", name: "Milk")
        let selected = await vm.selectRemote(hit: hit, client: mock).value

        let food = try XCTUnwrap(selected, "selectRemote must return a SelectedFood for a proxy hit")
        XCTAssertEqual(
            food.imageURL,
            "https://caloriest-api.comeodore.services/v1/image/moloko-1-galichyna",
            "SearchViewModel.makeSelectedFood must pass product.imageURL straight into SelectedFood.imageURL — a " +
                "direct passthrough. Catches: imageURL dropped, or the hit's (missing) imageURL used " +
                "instead of the resolved product's."
        )
    }

    func test_search_neverAsksForAnEstimateByItself() async {
        let mock = MockFoodSearchClient()
        mock.searchHandler = { _, _ in
            [MockFoodSearchClient.makeHit(slug: "spinach", name: "Spinach", kcal100: 23)]
        }
        let vm = SearchViewModel()
        vm.engine.typed = "spinach"
        vm.engine.runSearch(client: mock)
        await pollUntil(timeout: 2.0) { !vm.engine.loading }

        XCTAssertEqual(mock.aiLookupCallCount, 0,
                       "After a non-empty runSearch, only the TK /v1/search task runs — client.aiLookup must stay " +
                           "uncalled even once the TK search has fully resolved. Catches a " +
                           "deferred/completion-triggered AI auto-fire.")
        XCTAssertEqual(vm.engine.aiState, .gated,
                       "aiState remains .gated after the TK search completes; it only advances via an explicit " +
                           "runAILookup(client:) call.")
    }

    func test_estimate_isForTheSearchedText_notForWhatIsTypedSince() async {
        let mock = MockFoodSearchClient()
        mock.searchHandler = { _, _ in [] }
        mock.aiLookupHandler = { _ in nil }
        let vm = SearchViewModel()
        vm.engine.typed = "burger"
        vm.engine.runSearch(client: mock)
        await pollUntil(timeout: 2.0) { !vm.engine.loading }
        XCTAssertEqual(vm.engine.aiState, .gated, "Pre-condition: gated after the TK search completes")

        vm.engine.typed = "pizza"
        vm.engine.runAILookup(client: mock)
        await pollUntil(timeout: 2.0) { vm.engine.aiState != .loading }

        XCTAssertEqual(mock.aiLookupLastQuery, "burger",
                       "runAILookup calls client.aiLookup(query: committedQuery), NOT the currently typed text — " +
                           "covers the user retyping something else after searching but before tapping the " +
                           "AI-suggestion button. Catches committedQuery being swapped for typed.")
    }

    func test_newSearch_dropsTheEstimateOfTheOldOne() async {
        let mock = MockFoodSearchClient()
        let entryGate = AsyncGate()
        let releaseGate = AsyncGate()
        mock.searchHandler = { _, _ in [] }
        mock.aiLookupHandler = { _ in
            await entryGate.open()
            await releaseGate.wait()
            return MockFoodSearchClient.makeProduct(
                source: "gemini", slug: "stale-product", name: "Stale", kcal: 50, protein: 1, fat: 1, carbs: 1
            )
        }
        let vm = SearchViewModel()
        vm.engine.typed = "first query"
        vm.engine.runSearch(client: mock)
        await pollUntil(timeout: 2.0) { !vm.engine.loading }
        vm.engine.runAILookup(client: mock)
        await entryGate.wait()
        XCTAssertEqual(vm.engine.aiState, .loading, "Pre-condition: the first AI lookup is in flight")

        vm.engine.typed = "second query"
        vm.engine.runSearch(client: mock)

        XCTAssertEqual(vm.engine.aiState, .gated,
                       "A NEW runSearch while an AI lookup is in flight cancels the AI task and re-gates — aiState " +
                           "must flip to .gated synchronously for the new query, not remain .loading on the stale " +
                           "first query.")
        XCTAssertEqual(vm.engine.committedQuery, "second query")

        await releaseGate.open()
        try? await Task.sleep(for: .milliseconds(150))

        XCTAssertEqual(vm.engine.aiState, .gated,
                       "The cancelled first aiLookup task must not resolve into .loaded after being superseded — " +
                           "Task.checkCancellation() after client.aiLookup(...) returns must throw, leaving " +
                           "aiState untouched at .gated for the new query. Catches a missing aiTask?.cancel() in " +
                           "runSearch, or a missing checkCancellation in executeAILookup.")
        XCTAssertEqual(mock.aiLookupCallCount, 1,
                       "Only the first explicit runAILookup call reached the client; the superseding runSearch " +
                           "does not itself trigger a new AI call.")
    }

    func test_estimate_showsTheProductWithItsNumbers() async {
        let mock = MockFoodSearchClient()
        mock.aiLookupHandler = { _ in
            MockFoodSearchClient.makeProduct(
                found: true,
                source: "gemini",
                barcode: nil,
                slug: "gemini-burger",
                name: "Burger",
                brand: "Gemini",
                isLiquid: false,
                defaultServingG: 278,
                kcal: 225,
                protein: 9.7,
                fat: 14.4,
                carbs: 13.7
            )
        }
        mock.searchHandler = { _, _ in [] }
        let vm = SearchViewModel()
        vm.engine.typed = "burger"
        vm.engine.runSearch(client: mock)
        await pollUntil(timeout: 2.0) { !vm.engine.loading }
        vm.engine.runAILookup(client: mock)
        await pollUntil(timeout: 2.0) { vm.engine.aiState != .loading }

        guard case let .loaded(food) = vm.engine.aiState else {
            return XCTFail("aiState must be .loaded after a valid AI product; got \(vm.engine.aiState)")
        }
        XCTAssertEqual(food.name, "Burger",
                       "makeAISelectedFood: name from product.name (catches product.name ?? query falling through to query)")
        XCTAssertEqual(food.brand, "Gemini",
                       "makeAISelectedFood: brand from product.brand (catches dropped brand)")
        XCTAssertEqual(food.defaultServingG, 278,
                       "makeAISelectedFood: defaultServingG from product.defaultServingG (catches dropped serving size)")
        XCTAssertEqual(food.per100g.kcal, 225, accuracy: 0.001,
                       "makeAISelectedFood: per100g.kcal from product.per100g.kcal (catches kcal/protein field swap)")
        XCTAssertEqual(food.per100g.p, 9.7, accuracy: 0.001,
                       "makeAISelectedFood: per100g.p from product.per100g.protein (catches protein/fat swap)")
        XCTAssertEqual(food.per100g.f, 14.4, accuracy: 0.001,
                       "makeAISelectedFood: per100g.f from product.per100g.fat")
        XCTAssertEqual(food.per100g.c, 13.7, accuracy: 0.001,
                       "makeAISelectedFood: per100g.c from product.per100g.carbs")
        XCTAssertFalse(food.isLiquid, "makeAISelectedFood: isLiquid=false from product.isLiquid (catches defaulting to true)")
        guard case let .remote(slug, barcode) = food.provenance else {
            return XCTFail("makeAISelectedFood must produce .remote provenance; got \(food.provenance)")
        }
        XCTAssertEqual(slug, "gemini-burger",
                       "makeAISelectedFood: provenance .remote(slug:) from product.slug (catches empty slug)")
        XCTAssertNil(barcode,
                     "makeAISelectedFood: barcode nil (no barcode on AI results)")
    }

    func test_shopProductWithAMissingMacro_isNotPickedAtOnce() {
        let hit = MockFoodSearchClient.makeHit(
            slug: "instant-nil-protein", kcal100: 100, protein100: nil, fat100: 3, carbs100: 15, source: "zakaz"
        )
        let selected = SearchViewModel.makeInstantSelectedFood(hit: hit)
        XCTAssertNil(selected,
                     "Honest numbers: a hit missing protein100 must not be instantly promoted — never fabricate a " +
                         "macro. Catches the protein guard being dropped or defaulted to 0, which would silently " +
                         "zero-fill a real macro value.")
    }

    func test_shopProductWithAllNumbers_isPickedAtOnceAsShown() throws {
        let hit = MockFoodSearchClient.makeHit(
            slug: "moloko-1-galichyna",
            name: "Молоко 1% Галичина",
            brand: "Галичина",
            kcal100: 38.0,
            protein100: 3.2,
            fat100: 1.0,
            carbs100: 4.7,
            isLiquid: true,
            source: "zakaz",
            imageURL: "https://cdn.zakaz.ua/images/moloko-1-galichyna.jpg"
        )

        let food = try XCTUnwrap(SearchViewModel.makeInstantSelectedFood(hit: hit),
                                 "A hit with a valid source and all four per-100g macros present must produce a " +
                                     "non-nil SelectedFood.")

        XCTAssertEqual(food.name, "Молоко 1% Галичина",
                       "SelectedFood.name comes straight from hit.name.")
        XCTAssertEqual(food.brand, "Галичина",
                       "SelectedFood.brand comes straight from hit.brand.")
        XCTAssertEqual(food.per100g.kcal, 38.0, accuracy: 0.001,
                       "per100g == CachedMacros(kcal: hit.kcal100, ...).")
        XCTAssertEqual(food.per100g.p, 3.2, accuracy: 0.001,
                       "per100g.p == hit.protein100. Catches a protein/fat field swap.")
        XCTAssertEqual(food.per100g.f, 1.0, accuracy: 0.001,
                       "per100g.f == hit.fat100.")
        XCTAssertEqual(food.per100g.c, 4.7, accuracy: 0.001,
                       "per100g.c == hit.carbs100.")
        XCTAssertNil(food.defaultServingG,
                     "defaultServingG == nil for an instant pick — no /v1/product round trip happened to learn a " +
                         "serving size.")
        XCTAssertEqual(
            food.imageURL,
            "https://caloriest-api.comeodore.services/v1/image/moloko-1-galichyna",
            "imageURL is the stable proxy form CatalogPicture.address(slug: hit.slug) — built from " +
                "hit.slug, NOT hit.imageURL (which here points at a different retailer CDN URL to isolate this). " +
                "Catches the mapper passing hit.imageURL straight through instead of computing the proxy-stable form."
        )
        XCTAssertTrue(food.isLiquid,
                      "isLiquid == hit.isLiquid ?? false — a true hit.isLiquid must thread through as true.")
        XCTAssertEqual(food.source, .zakaz,
                       "source == the FoodSource parsed from hit.source (\"zakaz\").")
        guard case let .remote(slug, barcode) = food.provenance else {
            return XCTFail("Provenance must be .remote; got \(food.provenance)")
        }
        XCTAssertEqual(slug, "moloko-1-galichyna",
                       "provenance == .remote(slug: hit.slug, barcode: hit.barcode).")
        XCTAssertNil(barcode,
                     "A hit without a barcode must not get one made up.")
    }

    func test_detailsThatArriveLater_keepTheIdentityOfThePick_andBringTheBarcode() throws {
        let hit = MockFoodSearchClient.makeHit(slug: "hit-slug-a", name: "Hit Name", source: "zakaz")
        let product = MockFoodSearchClient.makeProduct(
            source: "zakaz",
            barcode: "4820000000099",
            slug: "product-slug-b",
            name: "Product Name",
            kcal: 100, protein: 5, fat: 3, carbs: 10
        )

        let food = try XCTUnwrap(
            SearchViewModel.makeEnrichedSelectedFood(hit: hit, product: product),
            "makeEnrichedSelectedFood must return a SelectedFood for a found product with a valid source."
        )

        guard case let .remote(slug, barcode) = food.provenance else {
            return XCTFail("Provenance must be .remote; got \(food.provenance)")
        }
        XCTAssertEqual(slug, "hit-slug-a",
                       "makeEnrichedSelectedFood PINS provenance slug to hit.slug even when product.slug " +
                           "('product-slug-b') differs — unlike the long-standing makeSelectedFood, which prefers " +
                           "product.slug ?? hit.slug. Catches the enriched path falling back to the old " +
                           "product-slug-preferring behaviour.")
        XCTAssertEqual(barcode, "4820000000099",
                       "barcode comes from product.barcode on the enriched path.")
    }

    func test_detailsWithoutAServing_keepTheServingOfThePick() throws {
        let hit = MockFoodSearchClient.makeHit(
            slug: "off-fallback-hit", name: "Coca-Cola 330ml", defaultServingG: 330, source: "zakaz"
        )
        let product = MockFoodSearchClient.makeProduct(
            source: "off", slug: "off-fallback-hit", name: "Coca-Cola", defaultServingG: nil,
            kcal: 42, protein: 0, fat: 0, carbs: 10.6
        )

        let food = try XCTUnwrap(
            SearchViewModel.makeEnrichedSelectedFood(hit: hit, product: product),
            "makeEnrichedSelectedFood must return a SelectedFood for a found product with a valid source."
        )

        XCTAssertEqual(food.defaultServingG ?? -1, 330, accuracy: 0.001,
                       "The background /v1/product enrichment may fall back zakaz→Open Food Facts; an OFF payload " +
                           "carries NO serving (defaultServingG null). The enrich in-place replace must never " +
                           "downgrade a serving the search hit already delivered — 'defaultServingG: " +
                           "product.defaultServingG ?? hit.defaultServingG', mirroring the adjacent " +
                           "name/brand/isLiquid ?? fallbacks. Catches a regression back to product-only (bare " +
                           "`product.defaultServingG`), which would silently drop the 330ml serving to nil.")
    }
}
