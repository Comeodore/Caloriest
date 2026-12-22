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

    func test_runSearch_emptyTypedQuery_isNoOp_perSpec5_3SearchOnTap() {
        let client = MockFoodSearchClient()
        let vm = NewIngredientSearchViewModel()
        vm.engine.typed = "   "
        vm.engine.runSearch(client: client)
        XCTAssertEqual(client.searchCallCount, 0,
                       "recipes.md §5.3: proxy search is search-on-tap with a non-empty trimmed query — whitespace " +
                           "must not hit the proxy.")
        XCTAssertFalse(vm.engine.searched,
                       "An empty submit leaves the idle empty-state in place.")
        XCTAssertEqual(vm.engine.aiState, .idle,
                       "New AI-gate spec: an empty/whitespace query is still a no-op — aiState must stay .idle, " +
                           "never flip to .gated.")
    }

    func test_typedMutation_neverTriggersSearch_perSpec5_3NeverOnType() async throws {
        let client = MockFoodSearchClient()
        let vm = NewIngredientSearchViewModel()
        vm.engine.typed = "espresso"
        try await Task.sleep(for: .milliseconds(150))
        XCTAssertEqual(client.searchCallCount, 0,
                       "recipes.md §5.3: 'search-on-tap, never on-type' — typing alone must not call the proxy.")
        XCTAssertEqual(client.aiLookupCallCount, 0,
                       "recipes.md §5.3: the Gemini lookup also fires only on submit.")
    }

    func test_runSearch_startsOnlyTKSearch_gatesAI_neverCallsAILookup() async {
        let client = MockFoodSearchClient()
        client.searchHandler = { _, _ in [self.espressoHit()] }
        let vm = NewIngredientSearchViewModel()
        vm.engine.typed = "espresso"

        vm.engine.runSearch(client: client)

        XCTAssertTrue(vm.engine.searched,
                      "Submit flips searched synchronously so the idle state swaps to the sections.")
        XCTAssertEqual(vm.engine.committedQuery, "espresso",
                       "The trimmed query is captured at submit time.")
        XCTAssertEqual(vm.engine.aiState, .gated,
                       "New AI-gate spec: after a non-empty runSearch, aiState == .gated — the Gemini lookup no " +
                           "longer auto-fires alongside the TK search.")

        await pollUntil(timeout: 2.0) { !vm.engine.loading }

        XCTAssertEqual(client.searchCallCount, 1,
                       "recipes.md §5.3 (updated): one submit → exactly one TK search call.")
        XCTAssertEqual(client.aiLookupCallCount, 0,
                       "New AI-gate spec: client.aiLookup is NEVER called by runSearch — only the TK /v1/search " +
                           "task runs. Catches the old auto-fire surviving the refactor.")
        XCTAssertEqual(vm.engine.results.map(\.slug), ["espresso"],
                       "TK hits land in dbResults for the 'From the database' section.")
        XCTAssertEqual(vm.engine.aiState, .gated,
                       "aiState remains .gated once the TK search completes — it only advances via an explicit " +
                           "runAILookup(client:) call.")
    }

    func test_runAILookup_afterGate_callsClientOnce_withCommittedQuery_andMapsToLoaded() async throws {
        let client = MockFoodSearchClient()
        client.searchHandler = { _, _ in [self.espressoHit()] }
        client.aiLookupHandler = { query in MockFoodSearchClient.makeProduct(slug: "gemini-espresso", name: "AI \(query)") }
        let vm = NewIngredientSearchViewModel()
        vm.engine.typed = "espresso"
        vm.engine.runSearch(client: client)
        await pollUntil(timeout: 2.0) { !vm.engine.loading }
        XCTAssertEqual(vm.engine.aiState, .gated, "Pre-condition: gated after the TK search completes")

        vm.engine.runAILookup(client: client)
        await pollUntil(timeout: 2.0) { vm.engine.aiState != .loading }

        XCTAssertEqual(client.aiLookupCallCount, 1,
                       "recipes.md §5.3 (updated gate): tapping the AI trigger fires exactly one Gemini lookup.")
        XCTAssertEqual(client.aiLookupLastQuery, "espresso",
                       "New AI-gate spec: runAILookup calls client.aiLookup with committedQuery.")
        let expectedSelected = try XCTUnwrap(SearchViewModel.makeAISelectedFood(
            query: "espresso",
            product: MockFoodSearchClient.makeProduct(slug: "gemini-espresso", name: "AI espresso")
        ))
        XCTAssertEqual(vm.engine.aiState, .loaded(expectedSelected),
                       "The Gemini payload is cached on the VM for the 'Searched by Gemini' row.")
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

    func test_searchAndSelectFlow_neverCallsBarcodeAPI_namespaceCallShape_perSpec6Isolation() async {
        let client = MockFoodSearchClient()
        client.searchHandler = { _, _ in [self.espressoHit()] }
        client.aiLookupHandler = { _ in nil }
        client.productHandler = { slug in
            MockFoodSearchClient.makeProduct(slug: slug, name: "Espresso", brand: nil, kcal: 5)
        }
        let vm = NewIngredientSearchViewModel()
        vm.engine.typed = "espresso"
        vm.engine.runSearch(client: client)
        await pollUntil(timeout: 2.0) { !vm.engine.loading }
        _ = await vm.selectDB(hit: espressoHit(), client: client).value
        vm.engine.runAILookup(client: client)
        await pollUntil(timeout: 2.0) { vm.engine.aiState != .loading }

        XCTAssertEqual(client.barcodeCallCount, 0,
                       "recipes.md §6 namespace isolation: the ingredient SEARCH flow exercises only " +
                           "search/product/aiLookup — /v1/barcode belongs to the scan path, and no foods repository " +
                           "exists anywhere in this VM's dependency surface (it takes only FoodSearchClientProtocol).")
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

    func test_makeIngredientFromProduct_zakazSource_resolvesToZakaz() throws {
        let product = MockFoodSearchClient.makeProduct(
            source: "zakaz",
            slug: "test-product", name: "Yoghurt",
            kcal: 120, protein: 8, fat: 5, carbs: 12
        )
        let ingredient = try XCTUnwrap(NewIngredientSearchViewModel.makeIngredient(
            product: product, fallbackName: "Fallback", fallbackIsLiquid: nil
        ))
        XCTAssertEqual(ingredient.source, .zakaz,
                       "CLAUDE.md §6 (updated): NewIngredientSearchViewModel.makeIngredient(product:) resolves " +
                           "FoodSource from product.source via FoodSource(rawValue:) — a 'zakaz' proxy " +
                           "source must resolve to .zakaz. Catches the source being ignored in favour of a fixed case.")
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

    func test_assigningTyped_doesNotAutoFireSearch_perKeystrokeGuard_perSpec7_2_1() async throws {
        let client = MockFoodSearchClient()
        let vm = NewIngredientSearchViewModel()

        vm.engine.typed = "espresso"
        try await Task.sleep(for: .milliseconds(150))

        XCTAssertEqual(
            vm.engine.typed,
            "espresso",
            "CLAUDE.md §7.2.1: vm.engine.typed is a plain stored property — assigning it must not fire any search."
        )
        XCTAssertFalse(
            vm.engine.searched,
            "CLAUDE.md §7.2.1 per-keystroke guard: assigning typed must NOT flip searched — " +
                "catches a didSet on typed that calls runSearch automatically."
        )
        XCTAssertFalse(
            vm.engine.loading,
            "CLAUDE.md §7.2.1 per-keystroke guard: assigning typed must leave dbLoading false — " +
                "catches any implicit search triggered by property assignment."
        )
        XCTAssertEqual(
            client.searchCallCount,
            0,
            "CLAUDE.md §7.2.1: only an explicit runSearch(client:) invocation may call the proxy — " +
                "catches a didSet / property observer that fires the remote call on every keystroke."
        )
        XCTAssertEqual(
            client.aiLookupCallCount,
            0,
            "CLAUDE.md §7.2.1: the per-keystroke guard covers both TK and Gemini paths — " +
                "catches a property observer that also fires aiLookup automatically."
        )
    }

    func test_clear_cancelsAndResetsEverything() async {
        let client = MockFoodSearchClient()
        client.searchHandler = { _, _ in [self.espressoHit()] }
        client.aiLookupHandler = { _ in MockFoodSearchClient.makeProduct(slug: "gemini-espresso") }
        let vm = NewIngredientSearchViewModel()
        vm.engine.typed = "espresso"
        vm.engine.runSearch(client: client)
        await pollUntil(timeout: 2.0) { !vm.engine.loading }
        vm.engine.runAILookup(client: client)
        await pollUntil(timeout: 2.0) { vm.engine.aiState != .loading }

        vm.engine.clear()

        XCTAssertEqual(vm.engine.typed, "", "The × affordance clears the typed text.")
        XCTAssertFalse(vm.engine.searched, "Clear returns the page to the idle empty state.")
        XCTAssertTrue(vm.engine.results.isEmpty, "Clear drops the TK results.")
        XCTAssertEqual(vm.engine.aiState, .idle, "Clear resets the Gemini section.")
        XCTAssertNil(vm.engine.searchError, "Clear drops any error caption.")
    }

    func test_runSearch_warmsFirstEightImageURLs_withDeadlinePoint6() async throws {
        let client = MockFoodSearchClient()
        let warmer = MockFoodImageWarmer()
        let hits = (1...10).map { i in
            MockFoodSearchClient.makeHit(slug: "slug-\(i)", name: "Food \(i)", imageURL: "https://x.test/\(i).jpg")
        }
        client.searchHandler = { _, _ in hits }
        let vm = NewIngredientSearchViewModel(imageWarmer: warmer)
        vm.engine.typed = "food"
        vm.engine.runSearch(client: client)
        await pollUntil(timeout: 2.0) { !vm.engine.loading }

        XCTAssertEqual(warmer.callCount, 1,
                       "Task spec: runSearch must warm exactly once per successful search.")
        let expectedURLs = try (1...8).map { i in try XCTUnwrap(URL(string: "https://x.test/\(i).jpg")) }
        XCTAssertEqual(warmer.lastURLs, expectedURLs,
                       "Task spec: 'warm(urls: first-8 image URLs of hits, deadline: 0.6)' — identical gate " +
                           "contract to SearchViewModel; with 10 hits, exactly hits 1-8's URLs, in order, must " +
                           "be warmed. Catches wrong limit or a reordered/unrelated URL set.")
        XCTAssertEqual(warmer.lastDeadline, 0.6,
                       "Task spec: the warm deadline is a fixed 0.6s. Catches a wrong literal or a dropped parameter.")
        XCTAssertEqual(vm.engine.results.count, 10,
                       "All 10 hits still publish to dbResults regardless of the 8-URL warm cap.")
    }

    func test_runSearch_hitsWithoutImageURL_excludedFromWarmList_butAllStillPublished() async throws {
        let client = MockFoodSearchClient()
        let warmer = MockFoodImageWarmer()
        let hits = [
            MockFoodSearchClient.makeHit(slug: "no-image", name: "No Image", imageURL: nil),
            MockFoodSearchClient.makeHit(slug: "has-image", name: "Has Image", imageURL: "https://x.test/img.jpg"),
            MockFoodSearchClient.makeHit(slug: "blank-image", name: "Blank Image", imageURL: "   ")
        ]
        client.searchHandler = { _, _ in hits }
        let vm = NewIngredientSearchViewModel(imageWarmer: warmer)
        vm.engine.typed = "mixed"
        vm.engine.runSearch(client: client)
        await pollUntil(timeout: 2.0) { !vm.engine.loading }

        XCTAssertEqual(warmer.lastURLs, try [XCTUnwrap(URL(string: "https://x.test/img.jpg"))],
                       "Task spec: a hit with a nil or whitespace-only imageURL contributes nothing to the warm " +
                           "list, while a hit with a real imageURL does. Catches the exclusion being applied " +
                           "backwards or all-or-nothing.")
        XCTAssertEqual(vm.engine.results.count, 3,
                       "Task spec: publishing is unaffected by which hits have images — all 3 hits land in " +
                           "dbResults even though only 1 had an image to warm. Catches a bug that filters " +
                           "published results down to only image-bearing hits.")
    }

    func test_runSearch_emptyResults_stillCallsWarmer_withEmptyURLs() async {
        let client = MockFoodSearchClient()
        let warmer = MockFoodImageWarmer()
        client.searchHandler = { _, _ in [] }
        let vm = NewIngredientSearchViewModel(imageWarmer: warmer)
        vm.engine.typed = "nothing"
        vm.engine.runSearch(client: client)
        await pollUntil(timeout: 2.0) { !vm.engine.loading }

        XCTAssertEqual(warmer.callCount, 1,
                       "Task spec: 'on successful client.search, the VM awaits warm(...)' unconditionally on the " +
                           "success path — even a zero-hit result must still call warm (with an empty URL list), " +
                           "not skip the gate. Catches a guard on !hits.isEmpty around the warm call.")
        XCTAssertEqual(warmer.lastURLs, [],
                       "An empty hit list warms an empty URL list, not a stale/previous value.")
    }

    func test_runSearch_doesNotPublishResults_whileWarmerPending() async {
        let client = MockFoodSearchClient()
        let warmer = MockFoodImageWarmer()
        let entryGate = AsyncGate()
        let releaseGate = AsyncGate()
        warmer.warmHandler = { _, _ in
            await entryGate.open()
            await releaseGate.wait()
        }
        client.searchHandler = { _, _ in
            [MockFoodSearchClient.makeHit(slug: "gated", name: "Gated Food", imageURL: "https://x.test/gated.jpg")]
        }
        let vm = NewIngredientSearchViewModel(imageWarmer: warmer)
        vm.engine.typed = "gated"
        vm.engine.runSearch(client: client)

        await entryGate.wait()

        XCTAssertTrue(vm.engine.loading,
                      "Task spec: 'the VM awaits warm(...) BEFORE ... flipping searchLoading = false' (dbLoading " +
                          "here) — while the warmer is still pending, dbLoading must still be true. Catches " +
                          "publish-before-warm reordering.")
        XCTAssertTrue(vm.engine.results.isEmpty,
                      "Task spec: dbResults must stay empty while the warmer has not yet resolved. Catches " +
                          "publishing dbResults before awaiting warm.")

        await releaseGate.open()
        await pollUntil(timeout: 2.0) { !vm.engine.loading }

        XCTAssertEqual(vm.engine.results.map(\.slug), ["gated"],
                       "Task spec: once the warmer resolves, the search results DO publish.")
    }

    func test_runSearch_errorPath_neverCallsWarmer() async {
        let client = MockFoodSearchClient()
        let warmer = MockFoodImageWarmer()
        client.searchHandler = { _, _ in throw ProxyError.offline }
        let vm = NewIngredientSearchViewModel(imageWarmer: warmer)
        vm.engine.typed = "offline-query"
        vm.engine.runSearch(client: client)
        await pollUntil(timeout: 2.0) { vm.engine.searchError != nil }

        XCTAssertEqual(warmer.callCount, 0,
                       "Task spec: 'error paths ... do not change' — when client.search throws, warm must never " +
                           "be called; the guard is 'on successful client.search'. Catches warm being called " +
                           "unconditionally before the throwing call is checked.")
    }

    func test_runSearch_cancellationWhileWarmerPending_suppressesPublish() async {
        let client = MockFoodSearchClient()
        let warmer = MockFoodImageWarmer()
        let entryGate = AsyncGate()
        let releaseGate = AsyncGate()
        warmer.warmHandler = { _, _ in
            await entryGate.open()
            await releaseGate.wait()
        }
        client.searchHandler = { _, _ in
            [MockFoodSearchClient.makeHit(slug: "should-not-publish", name: "Should Not Publish",
                                          imageURL: "https://x.test/x.jpg")]
        }
        let vm = NewIngredientSearchViewModel(imageWarmer: warmer)
        vm.engine.typed = "cancel-me"
        vm.engine.runSearch(client: client)

        await entryGate.wait()
        vm.engine.clear()
        await releaseGate.open()

        try? await Task.sleep(for: .milliseconds(150))

        XCTAssertTrue(vm.engine.results.isEmpty,
                      "Task spec: 'cancellation between warm and publish suppresses publishing' — clear() " +
                          "cancels the in-flight search task while it is suspended inside warm(); once warm() " +
                          "resumes, the post-warm Task.checkCancellation() must throw and the cancelled task " +
                          "must NOT overwrite dbResults with the stale hit it fetched before cancellation. " +
                          "Catches a missing/removed second checkCancellation() call after the warm() await.")
        XCTAssertEqual(warmer.callCount, 1,
                       "Sanity: warm was entered exactly once for the cancelled task (clear() does not " +
                           "retrigger a second search).")
    }

    func test_runAILookup_fromIdleState_isNoOp_forIngredientSearch() {
        let client = MockFoodSearchClient()
        let vm = NewIngredientSearchViewModel()
        vm.engine.runAILookup(client: client)
        XCTAssertEqual(vm.engine.aiState, .idle,
                       "New AI-gate spec: runAILookup only acts when aiState == .gated — from .idle (no prior " +
                           "runSearch) it must be a no-op on the ingredient-search passthrough too.")
        XCTAssertEqual(client.aiLookupCallCount, 0,
                       "A no-op runAILookup must never reach the client.")
    }

    func test_runAILookup_usesCommittedQuery_notCurrentlyTypedText_forIngredientSearch() async {
        let client = MockFoodSearchClient()
        client.searchHandler = { _, _ in [self.espressoHit()] }
        client.aiLookupHandler = { _ in nil }
        let vm = NewIngredientSearchViewModel()
        vm.engine.typed = "espresso"
        vm.engine.runSearch(client: client)
        await pollUntil(timeout: 2.0) { !vm.engine.loading }
        XCTAssertEqual(vm.engine.aiState, .gated, "Pre-condition: gated after the TK search completes")

        vm.engine.typed = "cappuccino"
        vm.engine.runAILookup(client: client)
        await pollUntil(timeout: 2.0) { vm.engine.aiState != .loading }

        XCTAssertEqual(client.aiLookupLastQuery, "espresso",
                       "New AI-gate spec: runAILookup calls client.aiLookup(query: committedQuery), NOT the " +
                           "currently typed text — covers retyping after searching but before tapping the AI " +
                           "trigger, on the ingredient-search passthrough.")
    }
}
