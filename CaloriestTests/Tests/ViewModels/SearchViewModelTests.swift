import XCTest
@testable import Caloriest

@MainActor
final class SearchViewModelTests: BaseTestCase {

    func test_init_defaultState_typedEmpty_searchedFalse_tabLibrary() {
        let vm = SearchViewModel()
        XCTAssertEqual(vm.typed, "",
                       "CLAUDE.md §7.2.1: typed starts empty — no pre-filled query")
        XCTAssertEqual(vm.committedQuery, "",
                       "CLAUDE.md §7.2.1: committedQuery starts empty — no search has been submitted yet")
        XCTAssertFalse(vm.searched,
                       "CLAUDE.md §7.2.1: searched starts false — 'has the user tapped Search at least once'")
        XCTAssertEqual(vm.tab, .library,
                       "CLAUDE.md §7.2.1: tab defaults to .library")
        XCTAssertTrue(vm.remoteResults.isEmpty,
                      "CLAUDE.md §7.2.1: remoteResults starts empty — no proxy query has fired yet")
        XCTAssertFalse(vm.searchLoading,
                       "CLAUDE.md §7.2.1: searchLoading starts false — no in-flight request")
        XCTAssertNil(vm.searchError,
                     "CLAUDE.md §7.2.1: searchError starts nil")
    }

    func test_typedSetting_doesNotFlipSearched_perSchema7_2_1_searchOnlyOnTap() async throws {
        let vm = SearchViewModel()
        vm.typed = "milk"
        try await Task.sleep(for: .milliseconds(200))
        XCTAssertFalse(vm.searched,
                       "CLAUDE.md §7.2.1: 'Search-only-on-tap is non-negotiable.' " +
                           "Setting typed must NOT flip searched — only explicit runSearch(client:) does.")
        XCTAssertTrue(vm.remoteResults.isEmpty,
                      "CLAUDE.md §7.2.1: remoteResults stays empty until runSearch is explicitly called")
        XCTAssertFalse(vm.searchLoading,
                       "CLAUDE.md §7.2.1: searchLoading stays false until runSearch is explicitly called")
    }

    func test_runSearch_emptyQuery_doesNotCallClient_perSchema7_2_1() {
        let mock = MockFoodSearchClient()
        let vm = SearchViewModel()
        vm.typed = "   "
        vm.runSearch(client: mock)
        XCTAssertEqual(mock.searchCallCount, 0,
                       "CLAUDE.md §7.2.1: 'guard non-empty trimmed query' — whitespace-only typed must not call client.search")
        XCTAssertFalse(vm.searched,
                       "CLAUDE.md §7.2.1: searched must remain false when runSearch is a no-op due to empty query")
        XCTAssertEqual(vm.aiState, .idle,
                       "New AI-gate spec: an empty/whitespace query is still a no-op — aiState must stay .idle, " +
                           "never flip to .gated. Catches the empty-query guard being placed after the aiState assignment.")
    }

    func test_runSearch_setsSearchedTrueAndSearchLoading_beforeClientReturns() {
        let mock = MockFoodSearchClient()
        mock.searchHandler = { _, _ in
            try await Task.sleep(for: .milliseconds(300))
            return []
        }
        let vm = SearchViewModel()
        vm.typed = "apple"
        vm.runSearch(client: mock)
        XCTAssertTrue(vm.searched,
                      "CLAUDE.md §7.2.1: searched flips true synchronously when runSearch fires (before client returns)")
        XCTAssertTrue(vm.searchLoading,
                      "CLAUDE.md §7.2.1: searchLoading flips true synchronously when runSearch fires")
        XCTAssertEqual(vm.committedQuery, "apple",
                       "CLAUDE.md §7.2.1: committedQuery captures the trimmed query at runSearch time")
    }

    func test_runSearch_callsClientOnce_andPopulatesRemoteResults() async {
        let mock = MockFoodSearchClient()
        mock.searchHandler = { _, _ in
            [MockFoodSearchClient.makeHit(slug: "whole-milk", name: "Whole Milk", kcal100: 61)]
        }
        let vm = SearchViewModel()
        vm.typed = "milk"
        vm.runSearch(client: mock)
        await pollUntil(timeout: 2.0) { !vm.searchLoading }
        XCTAssertEqual(mock.searchCallCount, 1,
                       "CLAUDE.md §7.2.1: runSearch fires exactly one search call for one tap")
        XCTAssertEqual(mock.searchLastQuery, "milk",
                       "CLAUDE.md §7.2.5: client.search(query:page:) receives the trimmed typed value")
        XCTAssertEqual(mock.searchLastPage, 0,
                       "CLAUDE.md §7.2.5: page=0 per docs/decisions/food-data-source.md §Contract 'GET /v1/search?q=&page=0'")
        XCTAssertEqual(vm.remoteResults.count, 1,
                       "CLAUDE.md §7.2.1: remoteResults populated from proxy hits")
        XCTAssertFalse(vm.searchLoading,
                       "CLAUDE.md §7.2.1: searchLoading clears after client returns")
    }

    func test_runSearch_proxyOfflineError_setsSearchError_offline() async {
        let mock = MockFoodSearchClient()
        mock.searchHandler = { _, _ in throw FoodSearchError.offline }
        let vm = SearchViewModel()
        vm.typed = "banana"
        vm.runSearch(client: mock)
        await pollUntil(timeout: 2.0) { vm.searchError != nil }
        XCTAssertEqual(vm.searchError, .offline,
                       "CLAUDE.md §7.2.1: FoodSearchError.offline → SearchError.offline in the VM. " +
                           "Spec source: SearchError.init(_ source: FoodSearchError) { case .offline: self = .offline }")
        XCTAssertFalse(vm.searchLoading,
                       "CLAUDE.md §7.2.1: searchLoading clears when client throws")
        XCTAssertTrue(vm.remoteResults.isEmpty,
                      "CLAUDE.md §7.2.1: remoteResults cleared on error")
    }

    func test_runSearch_proxyUnavailableError_setsSearchError_unreachable() async {
        let mock = MockFoodSearchClient()
        mock.searchHandler = { _, _ in throw FoodSearchError.proxyUnavailable }
        let vm = SearchViewModel()
        vm.typed = "coffee"
        vm.runSearch(client: mock)
        await pollUntil(timeout: 2.0) { vm.searchError != nil }
        XCTAssertEqual(vm.searchError, .unreachable,
                       "CLAUDE.md §7.2.1: FoodSearchError.proxyUnavailable → SearchError.unreachable. " +
                           "Spec source: 'case .proxyUnavailable: self = .unreachable' in SearchError.init")
    }

    func test_runSearch_malformedError_setsSearchError_generic() async {
        let mock = MockFoodSearchClient()
        mock.searchHandler = { _, _ in throw FoodSearchError.malformed }
        let vm = SearchViewModel()
        vm.typed = "tea"
        vm.runSearch(client: mock)
        await pollUntil(timeout: 2.0) { vm.searchError != nil }
        XCTAssertEqual(vm.searchError, .generic,
                       "CLAUDE.md §7.2.1: FoodSearchError.malformed → SearchError.generic. " +
                           "Spec source: 'case .malformed, .unknown: self = .generic'")
    }

    func test_runSearch_throwsCancellation_doesNotPopulateSearchError_perSchema7_2_1() async throws {
        let mock = MockFoodSearchClient()
        mock.searchHandler = { _, _ in throw CancellationError() }
        let vm = SearchViewModel()
        vm.typed = "orange"
        vm.runSearch(client: mock)
        try await Task.sleep(for: .milliseconds(200))
        XCTAssertNil(vm.searchError,
                     "CLAUDE.md §7.2.1: 'Let CancellationError propagate silently — it just means the user retyped'. " +
                         "CancellationError must NOT set searchError.")
    }

    func test_runSearch_secondCallSupersedesFirst_perSchema7_2_1() async throws {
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
        vm.typed = "query_one"
        vm.runSearch(client: mock)
        try await Task.sleep(for: .milliseconds(50))
        vm.typed = "query_two"
        vm.runSearch(client: mock)
        await pollUntil(timeout: 2.0) { !vm.searchLoading }
        XCTAssertEqual(vm.remoteResults.count, 1,
                       "CLAUDE.md §7.2.1: second runSearch cancels first in-flight task; only the second result lands")
        XCTAssertEqual(vm.remoteResults.first?.name, "Result Two",
                       "CLAUDE.md §7.2.1: remoteResults from second call, not the cancelled first call")
        XCTAssertEqual(vm.committedQuery, "query_two",
                       "CLAUDE.md §7.2.1: committedQuery reflects the last submitted query")
    }

    func test_clear_resetsTypedSearchedRemoteResults_keepsCommittedQuery_perSchema7_2_1() async {
        let mock = MockFoodSearchClient()
        mock.searchHandler = { _, _ in
            [MockFoodSearchClient.makeHit(slug: "oat-milk", name: "Oat Milk", kcal100: 40)]
        }
        let vm = SearchViewModel()
        vm.typed = "oat"
        vm.runSearch(client: mock)
        await pollUntil(timeout: 2.0) { !vm.searchLoading }
        XCTAssertFalse(vm.remoteResults.isEmpty, "Pre-condition: remoteResults has content before clear")
        XCTAssertEqual(vm.committedQuery, "oat", "Pre-condition: committedQuery is set before clear")

        vm.clear()

        XCTAssertEqual(vm.typed, "",
                       "CLAUDE.md §7.2.1: 'x clear button: resets typed=\"\"'")
        XCTAssertFalse(vm.searched,
                       "CLAUDE.md §7.2.1: 'clear: searched = false'")
        XCTAssertTrue(vm.remoteResults.isEmpty,
                      "CLAUDE.md §7.2.1: 'clear: remoteResults = []'")
        XCTAssertEqual(vm.committedQuery, "oat",
                       "CLAUDE.md §7.2.1: 'Keep committedQuery so what did I just search is still recoverable'; " +
                           "committedQuery is NOT reset by clear()")
    }

    func test_tabSwitch_doesNotClearRemoteResults_perSchema7_2_1() async {
        let mock = MockFoodSearchClient()
        mock.searchHandler = { _, _ in
            [MockFoodSearchClient.makeHit(slug: "banana", name: "Banana", kcal100: 89)]
        }
        let vm = SearchViewModel()
        vm.typed = "banana"
        vm.runSearch(client: mock)
        await pollUntil(timeout: 2.0) { !vm.searchLoading }

        XCTAssertEqual(vm.remoteResults.count, 1, "Pre-condition: one remote result present")
        vm.onTabChange(.recent)
        XCTAssertEqual(vm.remoteResults.count, 1,
                       "CLAUDE.md §7.2.1: 'Remote hits visually overlay the Library tab once searched==true; " +
                           "switching to Recent hides them' — remoteResults array is NOT cleared on tab switch; " +
                           "visibility is controlled by the View layer, not the VM")
        XCTAssertEqual(vm.tab, .recent,
                       "CLAUDE.md §7.2.1: tab changes to .recent on onTabChange(.recent)")
        XCTAssertTrue(vm.searched,
                      "CLAUDE.md §7.2.1: searched remains true across tab switches")
    }

    func test_runSearch_setsCommittedQuery_trimmed_evenBeforeClientReturns() {
        let mock = MockFoodSearchClient()
        mock.searchHandler = { _, _ in
            try await Task.sleep(for: .milliseconds(500))
            return []
        }
        let vm = SearchViewModel()
        vm.typed = "  mango  "
        vm.runSearch(client: mock)
        XCTAssertEqual(vm.committedQuery, "mango",
                       "CLAUDE.md §7.2.1: committedQuery = trimmed query set synchronously when runSearch fires; " +
                           "trimmed = 'mango' not '  mango  '")
    }

    func test_runSearch_clearsSearchError_onNewSearch() async {
        let mock = MockFoodSearchClient()
        mock.searchHandler = { _, _ in throw FoodSearchError.offline }
        let vm = SearchViewModel()
        vm.typed = "tea"
        vm.runSearch(client: mock)
        await pollUntil(timeout: 2.0) { vm.searchError != nil }
        XCTAssertNotNil(vm.searchError, "Pre-condition: searchError is set after first failing search")

        mock.searchHandler = { _, _ in [] }
        vm.typed = "tea2"
        vm.runSearch(client: mock)
        XCTAssertNil(vm.searchError,
                     "CLAUDE.md §7.2.1: 'searchError = nil' at the start of runSearch — " +
                         "a new search clears the previous error synchronously")
    }

    func test_selectRemote_hit_returnsSelectedFood_withRemoteProvenance() async throws {
        let mock = MockFoodSearchClient()
        mock.productHandler = { slug in
            MockFoodSearchClient.makeProduct(
                found: true,
                cached: true,
                source: "zakaz",
                barcode: nil,
                slug: slug,
                name: "Whole Milk",
                brand: "Галичина",
                kcal: 61,
                protein: 3.2,
                fat: 3.5,
                carbs: 4.8
            )
        }
        let vm = SearchViewModel()
        let hit = MockFoodSearchClient.makeHit(slug: "moloko-1-galichyna", name: "Milk", kcal100: 61)
        let selected = await vm.selectRemote(hit: hit, client: mock)

        let food = try XCTUnwrap(selected, "selectRemote must return a SelectedFood for a proxy hit")
        XCTAssertEqual(food.name, "Whole Milk",
                       "CLAUDE.md §7.2.1 + SearchViewModel.makeSelectedFood: product.name wins over hit.name when present")
        XCTAssertEqual(food.brand, "Галичина",
                       "CLAUDE.md §7.2.1: brand from the product response")
        XCTAssertEqual(food.per100g.kcal, 61, accuracy: 0.001,
                       "CLAUDE.md §7.2.1: kcal from per100g.kcal. Spec: proxy.protein/fat/carbs map to CachedMacros.p/f/c")
        XCTAssertEqual(food.per100g.p, 3.2, accuracy: 0.001,
                       "CLAUDE.md §7.2.1: per100g.protein → CachedMacros.p")
        XCTAssertEqual(food.per100g.f, 3.5, accuracy: 0.001,
                       "CLAUDE.md §7.2.1: per100g.fat → CachedMacros.f")
        XCTAssertEqual(food.per100g.c, 4.8, accuracy: 0.001,
                       "CLAUDE.md §7.2.1: per100g.carbs → CachedMacros.c")
        if case let .remote(slug, barcode) = food.provenance {
            XCTAssertEqual(slug, "moloko-1-galichyna",
                           "CLAUDE.md §7.2.1: selectRemote sets provenance .remote(slug:) from the product slug")
            XCTAssertNil(barcode,
                         "CLAUDE.md §7.2.1: barcode is nil for a search-path hit (no barcode in /v1/product response)")
        } else {
            XCTFail("selectRemote must produce .remote provenance, got \(String(describing: food.provenance))")
        }
    }

    func test_selectRemote_hit_source_zakaz_threadsIntoSelectedFood_expectedFromSpec() async throws {
        let mock = MockFoodSearchClient()
        mock.productHandler = { slug in
            MockFoodSearchClient.makeProduct(source: "zakaz", slug: slug, name: "Milk", kcal: 61)
        }
        let vm = SearchViewModel()
        let hit = MockFoodSearchClient.makeHit(slug: "moloko-1-galichyna", name: "Milk")
        let selected = await vm.selectRemote(hit: hit, client: mock)

        let food = try XCTUnwrap(selected, "selectRemote must return a SelectedFood for a proxy hit")
        XCTAssertEqual(food.source, .zakaz,
                       "docs/decisions/food-data-source.md rev 2.3: SelectedFood.source is parsed from the " +
                           "proxy's raw source string at construction — a 'zakaz' hit must carry source == .zakaz. " +
                           "Catches source dropped or defaulted despite a valid, parseable proxy string.")
    }

    func test_selectRemote_hit_imageURL_passesThroughFromProduct_perImageWiringSpec() async throws {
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
        let selected = await vm.selectRemote(hit: hit, client: mock)

        let food = try XCTUnwrap(selected, "selectRemote must return a SelectedFood for a proxy hit")
        XCTAssertEqual(
            food.imageURL,
            "https://caloriest-api.comeodore.services/v1/image/moloko-1-galichyna",
            "Task spec (image wiring): SearchViewModel.makeSelectedFood must pass product.imageURL straight " +
                "into SelectedFood.imageURL — a direct passthrough, like emoji. " +
                "Catches: imageURL dropped, or the hit's (missing) imageURL used instead of the resolved product's."
        )
    }

    func test_selectRemote_hit_productImageURLNil_selectedFoodImageURLNil_perImageWiringSpec() async throws {
        let mock = MockFoodSearchClient()
        mock.productHandler = { slug in
            MockFoodSearchClient.makeProduct(slug: slug, name: "Gemini-only Salad", imageURL: nil, kcal: 40)
        }
        let vm = SearchViewModel()
        let hit = MockFoodSearchClient.makeHit(slug: "gemini-only-salad", name: "Salad")
        let selected = await vm.selectRemote(hit: hit, client: mock)

        let food = try XCTUnwrap(selected)
        XCTAssertNil(
            food.imageURL,
            "Task spec (image wiring): 'nil for Gemini/AI products' — a nil product.imageURL must not be " +
                "backfilled with a fabricated value. Catches: a default placeholder URL being substituted."
        )
    }

    func test_selectRemote_productFoundFalse_returnsNil_perHonestMiss() async {
        let mock = MockFoodSearchClient()
        mock.productHandler = { slug in
            MockFoodSearchClient.makeNotFoundProduct(slug: slug)
        }
        let vm = SearchViewModel()
        let hit = MockFoodSearchClient.makeHit(slug: "missing-slug", name: "Missing")
        let selected = await vm.selectRemote(hit: hit, client: mock)
        XCTAssertNil(selected,
                     "CLAUDE.md §7.2.1 + food-data-source.md §Consequences: 'Honesty rule intact. " +
                         "A barcode/search miss is surfaced, never faked.' " +
                         "selectRemote must return nil when product.found == false.")
    }

    func test_selectRemote_productNilFromClient_returnsNil() async {
        let mock = MockFoodSearchClient()
        mock.productHandler = { _ in nil }
        let vm = SearchViewModel()
        let hit = MockFoodSearchClient.makeHit(slug: "nil-response-slug", name: "NilFood")
        let selected = await vm.selectRemote(hit: hit, client: mock)
        XCTAssertNil(selected,
                     "CLAUDE.md §7.2.1: selectRemote returns nil when client.product returns nil (HTTP 404 path)")
    }

    func test_selectRemote_unparseableSourceString_returnsNil_failsPickHonestly_expectedFromSpec() async {
        let mock = MockFoodSearchClient()
        mock.productHandler = { slug in
            MockFoodSearchClient.makeProduct(
                found: true,
                cached: true,
                source: "tk",
                barcode: nil,
                slug: slug,
                name: "Legacy Sourced Bread",
                kcal: 250
            )
        }
        let vm = SearchViewModel()
        let hit = MockFoodSearchClient.makeHit(slug: "legacy-bread", name: "Bread")
        let selected = await vm.selectRemote(hit: hit, client: mock)

        XCTAssertNil(selected,
                     "docs/decisions/food-data-source.md rev 2.3: an unparseable proxy source string (e.g. the " +
                         "historical 'tk') must fail the pick into the EXISTING miss path — selectRemote returns " +
                         "nil rather than threading a legacy string through or fabricating a default FoodSource. " +
                         "Catches the VM inventing/coercing a source instead of failing the pick.")
    }

    func test_makeSelectedFood_unparseableSourceString_returnsNil_expectedFromSpec() {
        let product = MockFoodSearchClient.makeProduct(source: "tk", slug: "legacy-slug", name: "Legacy Product", kcal: 100)
        let hit = MockFoodSearchClient.makeHit(slug: "legacy-slug", name: "Legacy Product")

        let selected = SearchViewModel.makeSelectedFood(hit: hit, product: product)

        XCTAssertNil(selected,
                     "docs/decisions/food-data-source.md rev 2.3: makeSelectedFood must return nil for an " +
                         "unparseable proxy source rather than fabricating a FoodSource via a catch-all fallback.")
    }

    func test_makeSelectedFood_incompletePer100g_proteinNil_returnsNil_expectedFromSpec() {
        let base = MockFoodSearchClient.makeProduct(
            source: "zakaz", slug: "incomplete-protein", name: "Incomplete Protein Product",
            kcal: 100, protein: 5, fat: 3, carbs: 20
        )
        let product = FoodProduct(
            found: base.found, cached: base.cached, source: base.source, barcode: base.barcode,
            slug: base.slug, name: base.name, brand: base.brand, isLiquid: base.isLiquid,
            defaultServingG: base.defaultServingG, servingName: base.servingName, emoji: base.emoji,
            imageURL: base.imageURL,
            per100g: ProxyMacros(kcal: base.per100g.kcal, protein: nil, fat: base.per100g.fat, carbs: base.per100g.carbs)
        )
        let hit = MockFoodSearchClient.makeHit(slug: "incomplete-protein", name: "Incomplete Protein Product")

        let selected = SearchViewModel.makeSelectedFood(hit: hit, product: product)

        XCTAssertNil(selected,
                     "CLAUDE.md honest-numbers rule: ProxyMacros.complete requires ALL FOUR per100g fields " +
                         "non-nil before a product may become a SelectedFood — a product with protein == nil " +
                         "must be dropped, never promoted with a fabricated 0g protein. " +
                         "Mutant: a guard that omits the protein check (or defaults it to 0) would let this " +
                         "through as a fake complete macro set.")
    }

    func test_makeSelectedFood_completePer100gIncludingZeros_neverZeroSubstituted_expectedFromSpec() throws {
        let product = MockFoodSearchClient.makeProduct(
            source: "zakaz", slug: "zero-macro-product", name: "Zero Macro Product",
            kcal: 41, protein: 0, fat: 0, carbs: 10.1
        )
        let hit = MockFoodSearchClient.makeHit(slug: "zero-macro-product", name: "Zero Macro Product")

        let selected = try XCTUnwrap(
            SearchViewModel.makeSelectedFood(hit: hit, product: product),
            "CLAUDE.md honest-numbers rule: legitimate zero macros (protein=0, fat=0) are COMPLETE data, not " +
                "missing data — ProxyMacros.complete must return non-nil when all four fields are present even " +
                "when some equal 0. Mutant: a completeness check using `!= 0` instead of `!= nil` would wrongly " +
                "drop this real product."
        )

        XCTAssertEqual(selected.per100g.kcal, 41, accuracy: 0.001,
                       "The exact kcal value must survive untouched.")
        XCTAssertEqual(selected.per100g.p, 0, accuracy: 0.001,
                       "The genuine zero protein value must survive untouched, not be swapped for another field's value.")
        XCTAssertEqual(selected.per100g.f, 0, accuracy: 0.001,
                       "The genuine zero fat value must survive untouched.")
        XCTAssertEqual(selected.per100g.c, 10.1, accuracy: 0.001,
                       "The exact carbs value must survive untouched — catches a decimal-truncation or field-swap mutant.")
    }

    func test_makeAISelectedFood_unparseableSourceString_returnsNil_expectedFromSpec() {
        let product = MockFoodSearchClient.makeProduct(source: "tk", slug: "legacy-ai-slug", name: "Legacy AI Product", kcal: 100)

        let selected = SearchViewModel.makeAISelectedFood(query: "legacy", product: product)

        XCTAssertNil(selected,
                     "docs/decisions/food-data-source.md rev 2.3: makeAISelectedFood must return nil for an " +
                         "unparseable proxy source — the AI path routes this into aiState = .failed, never a " +
                         "fabricated FoodSource.")
    }

    func test_makeAISelectedFood_incompletePer100g_kcalNil_returnsNil_expectedFromSpec() {
        let base = MockFoodSearchClient.makeProduct(
            source: "gemini", slug: "ai-incomplete-kcal", name: "AI Incomplete Kcal Product",
            kcal: 120, protein: 4, fat: 2, carbs: 18
        )
        let product = FoodProduct(
            found: base.found, cached: base.cached, source: base.source, barcode: base.barcode,
            slug: base.slug, name: base.name, brand: base.brand, isLiquid: base.isLiquid,
            defaultServingG: base.defaultServingG, servingName: base.servingName, emoji: base.emoji,
            imageURL: base.imageURL,
            per100g: ProxyMacros(kcal: nil, protein: base.per100g.protein, fat: base.per100g.fat, carbs: base.per100g.carbs)
        )

        let selected = SearchViewModel.makeAISelectedFood(query: "incomplete", product: product)

        XCTAssertNil(selected,
                     "CLAUDE.md honest-numbers rule: makeAISelectedFood must drop a Gemini result missing kcal " +
                         "rather than render a fabricated 0-kcal row. " +
                         "Mutant: a guard that checks only source/protein/fat/carbs but forgets kcal would let this through.")
    }

    func test_makeAISelectedFood_completePer100gIncludingZeros_neverZeroSubstituted_expectedFromSpec() throws {
        let product = MockFoodSearchClient.makeProduct(
            source: "gemini", slug: "ai-zero-macro-water", name: "Water",
            kcal: 0, protein: 0, fat: 0, carbs: 0
        )

        let selected = try XCTUnwrap(
            SearchViewModel.makeAISelectedFood(query: "water", product: product),
            "CLAUDE.md honest-numbers rule: an all-zero-but-COMPLETE macro set (e.g. water) is honest data, not " +
                "missing data — makeAISelectedFood must still return a SelectedFood. " +
                "Mutant: a completeness check that treats 0 as absent would wrongly reject water."
        )

        XCTAssertEqual(selected.per100g.kcal, 0, accuracy: 0.001,
                       "The genuine zero kcal value for water must survive untouched, never dropped as if missing.")
        XCTAssertEqual(selected.per100g.p, 0, accuracy: 0.001, "The genuine zero protein value must survive untouched.")
        XCTAssertEqual(selected.per100g.f, 0, accuracy: 0.001, "The genuine zero fat value must survive untouched.")
        XCTAssertEqual(selected.per100g.c, 0, accuracy: 0.001, "The genuine zero carbs value must survive untouched.")
    }

    func test_runAILookup_unparseableSourceProduct_setsAIStateFailed_expectedFromSpec() async {
        let mock = MockFoodSearchClient()
        mock.aiLookupHandler = { _ in
            MockFoodSearchClient.makeProduct(source: "tk", slug: "legacy-ai-burger", name: "Legacy Burger", kcal: 225)
        }
        mock.searchHandler = { _, _ in [] }
        let vm = SearchViewModel()
        vm.typed = "legacy burger"
        vm.runSearch(client: mock)
        await pollUntil(timeout: 2.0) { !vm.searchLoading }
        vm.runAILookup(client: mock)
        await pollUntil(timeout: 2.0) { vm.aiState != .loading }

        XCTAssertEqual(vm.aiState, .failed,
                       "docs/decisions/food-data-source.md rev 2.3: an unparseable proxy source on the AI path " +
                           "must route aiState to .failed (the existing miss path), never .loaded with a " +
                           "fabricated source. Catches makeAISelectedFood's nil being ignored and .loaded being " +
                           "set anyway.")
    }

    func test_runSearch_setsAIStateGated_synchronously_andNeverCallsAILookup() {
        let mock = MockFoodSearchClient()
        let vm = SearchViewModel()
        vm.typed = "burger"
        vm.runSearch(client: mock)
        XCTAssertEqual(vm.aiState, .gated,
                       "New AI-gate spec: FoodSearchEngine.runSearch no longer starts the AI lookup — aiState " +
                           "must flip to .gated synchronously on search tap, never .loading. " +
                           "Catches the old auto-fire aiState = .loading surviving the refactor.")
        XCTAssertEqual(mock.aiLookupCallCount, 0,
                       "New AI-gate spec: client.aiLookup must NEVER be called by runSearch — only an explicit " +
                           "runAILookup(client:) call may reach the AI client. Catches the gate being bypassed.")
    }

    func test_runSearch_neverCallsAILookup_evenAfterTKSearchCompletes() async {
        let mock = MockFoodSearchClient()
        mock.searchHandler = { _, _ in
            [MockFoodSearchClient.makeHit(slug: "spinach", name: "Spinach", kcal100: 23)]
        }
        let vm = SearchViewModel()
        vm.typed = "spinach"
        vm.runSearch(client: mock)
        await pollUntil(timeout: 2.0) { !vm.searchLoading }

        XCTAssertEqual(mock.aiLookupCallCount, 0,
                       "New AI-gate spec: after a non-empty runSearch, only the TK /v1/search task runs — " +
                           "client.aiLookup must stay uncalled even once the TK search has fully resolved. " +
                           "Catches a deferred/completion-triggered AI auto-fire.")
        XCTAssertEqual(vm.aiState, .gated,
                       "aiState remains .gated after the TK search completes; it only advances via an explicit " +
                           "runAILookup(client:) call.")
    }

    func test_runAILookup_setsAIStateLoading_synchronously_beforeClientReturns() {
        let mock = MockFoodSearchClient()
        mock.searchHandler = { _, _ in [] }
        mock.aiLookupHandler = { _ in
            try await Task.sleep(for: .milliseconds(500))
            return nil
        }
        let vm = SearchViewModel()
        vm.typed = "burger"
        vm.runSearch(client: mock)
        XCTAssertEqual(vm.aiState, .gated, "Pre-condition: gated synchronously after runSearch")

        vm.runAILookup(client: mock)

        XCTAssertEqual(vm.aiState, .loading,
                       "New AI-gate spec: runAILookup sets aiState = .loading synchronously BEFORE calling " +
                           "client.aiLookup — catches a missing or deferred state assignment.")
    }

    func test_runAILookup_nilResult_setsAIStateNotFound() async {
        let mock = MockFoodSearchClient()
        mock.aiLookupHandler = { _ in nil }
        mock.searchHandler = { _, _ in [] }
        let vm = SearchViewModel()
        vm.typed = "xyzzy-nosuchthing"
        vm.runSearch(client: mock)
        await pollUntil(timeout: 2.0) { !vm.searchLoading }
        vm.runAILookup(client: mock)
        await pollUntil(timeout: 2.0) { vm.aiState != .loading }
        XCTAssertEqual(vm.aiState, .notFound,
                       "SearchViewModel.executeAILookup: nil product → .notFound " +
                           "(spec: 'guard let product else { aiState = .notFound }'; " +
                           "catches wrong case assignment e.g. .failed or .idle)")
    }

    func test_runAILookup_fromIdleState_isNoOp() {
        let mock = MockFoodSearchClient()
        let vm = SearchViewModel()
        vm.runAILookup(client: mock)
        XCTAssertEqual(vm.aiState, .idle,
                       "New AI-gate spec: runAILookup only acts when aiState == .gated — from .idle it must be a " +
                           "no-op, leaving aiState untouched. Catches the guard being dropped or inverted.")
        XCTAssertEqual(mock.aiLookupCallCount, 0,
                       "A no-op runAILookup must never reach the client.")
    }

    func test_runAILookup_secondTapWhileLoading_isNoOp_doesNotDoubleCallClient() async {
        let mock = MockFoodSearchClient()
        let entryGate = AsyncGate()
        let releaseGate = AsyncGate()
        mock.searchHandler = { _, _ in [] }
        mock.aiLookupHandler = { _ in
            await entryGate.open()
            await releaseGate.wait()
            return nil
        }
        let vm = SearchViewModel()
        vm.typed = "tofu"
        vm.runSearch(client: mock)
        await pollUntil(timeout: 2.0) { !vm.searchLoading }
        vm.runAILookup(client: mock)
        await entryGate.wait()
        XCTAssertEqual(vm.aiState, .loading, "Pre-condition: the first tap put the lookup in flight")

        vm.runAILookup(client: mock)

        XCTAssertEqual(mock.aiLookupCallCount, 1,
                       "New AI-gate spec: runAILookup only acts when aiState == .gated — a second tap while " +
                           ".loading must be a no-op, never firing a second client.aiLookup call.")

        await releaseGate.open()
        await pollUntil(timeout: 2.0) { vm.aiState != .loading }
    }

    func test_runAILookup_fromLoadedState_isNoOp() async {
        let mock = MockFoodSearchClient()
        mock.searchHandler = { _, _ in [] }
        mock.aiLookupHandler = { _ in
            MockFoodSearchClient.makeProduct(
                source: "gemini", slug: "gemini-tofu", name: "Tofu", kcal: 80, protein: 8, fat: 4, carbs: 2
            )
        }
        let vm = SearchViewModel()
        vm.typed = "tofu"
        vm.runSearch(client: mock)
        await pollUntil(timeout: 2.0) { !vm.searchLoading }
        vm.runAILookup(client: mock)
        await pollUntil(timeout: 2.0) { vm.aiState != .loading }
        guard case .loaded = vm.aiState else {
            return XCTFail("Pre-condition: aiState must be .loaded")
        }

        vm.runAILookup(client: mock)

        XCTAssertEqual(mock.aiLookupCallCount, 1,
                       "New AI-gate spec: runAILookup is a no-op once aiState == .loaded — a repeat tap must not " +
                           "re-call the client.")
    }

    func test_runAILookup_fromNotFoundState_isNoOp() async {
        let mock = MockFoodSearchClient()
        mock.searchHandler = { _, _ in [] }
        mock.aiLookupHandler = { _ in nil }
        let vm = SearchViewModel()
        vm.typed = "xyzzy"
        vm.runSearch(client: mock)
        await pollUntil(timeout: 2.0) { !vm.searchLoading }
        vm.runAILookup(client: mock)
        await pollUntil(timeout: 2.0) { vm.aiState != .loading }
        XCTAssertEqual(vm.aiState, .notFound, "Pre-condition: aiState must be .notFound")

        vm.runAILookup(client: mock)

        XCTAssertEqual(mock.aiLookupCallCount, 1,
                       "New AI-gate spec: runAILookup is a no-op once aiState == .notFound — a repeat tap must " +
                           "not re-call the client.")
    }

    func test_runAILookup_fromRateLimitedState_isNoOp() async {
        let mock = MockFoodSearchClient()
        mock.searchHandler = { _, _ in [] }
        mock.aiLookupHandler = { _ in throw FoodSearchError.rateLimited }
        let vm = SearchViewModel()
        vm.typed = "pizza"
        vm.runSearch(client: mock)
        await pollUntil(timeout: 2.0) { !vm.searchLoading }
        vm.runAILookup(client: mock)
        await pollUntil(timeout: 2.0) { vm.aiState != .loading }
        XCTAssertEqual(vm.aiState, .rateLimited, "Pre-condition: aiState must be .rateLimited")

        vm.runAILookup(client: mock)

        XCTAssertEqual(mock.aiLookupCallCount, 1,
                       "New AI-gate spec: runAILookup is a no-op once aiState == .rateLimited — a repeat tap must " +
                           "not re-call the client.")
    }

    func test_runAILookup_fromFailedState_isNoOp() async {
        let mock = MockFoodSearchClient()
        mock.searchHandler = { _, _ in [] }
        mock.aiLookupHandler = { _ in throw FoodSearchError.proxyUnavailable }
        let vm = SearchViewModel()
        vm.typed = "sandwich"
        vm.runSearch(client: mock)
        await pollUntil(timeout: 2.0) { !vm.searchLoading }
        vm.runAILookup(client: mock)
        await pollUntil(timeout: 2.0) { vm.aiState != .loading }
        XCTAssertEqual(vm.aiState, .failed, "Pre-condition: aiState must be .failed")

        vm.runAILookup(client: mock)

        XCTAssertEqual(mock.aiLookupCallCount, 1,
                       "New AI-gate spec: runAILookup is a no-op once aiState == .failed — a repeat tap must not " +
                           "re-call the client.")
    }

    func test_runAILookup_usesCommittedQuery_notCurrentlyTypedTextAfterRetype() async {
        let mock = MockFoodSearchClient()
        mock.searchHandler = { _, _ in [] }
        mock.aiLookupHandler = { _ in nil }
        let vm = SearchViewModel()
        vm.typed = "burger"
        vm.runSearch(client: mock)
        await pollUntil(timeout: 2.0) { !vm.searchLoading }
        XCTAssertEqual(vm.aiState, .gated, "Pre-condition: gated after the TK search completes")

        vm.typed = "pizza"
        vm.runAILookup(client: mock)
        await pollUntil(timeout: 2.0) { vm.aiState != .loading }

        XCTAssertEqual(mock.aiLookupLastQuery, "burger",
                       "New AI-gate spec: runAILookup calls client.aiLookup(query: committedQuery), NOT the " +
                           "currently typed text — covers the user retyping something else after searching but " +
                           "before tapping the AI-suggestion button. Catches committedQuery being swapped for typed.")
    }

    func test_runSearch_whileAILookupInFlight_cancelsAITask_andReGatesForNewQuery() async {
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
        vm.typed = "first query"
        vm.runSearch(client: mock)
        await pollUntil(timeout: 2.0) { !vm.searchLoading }
        vm.runAILookup(client: mock)
        await entryGate.wait()
        XCTAssertEqual(vm.aiState, .loading, "Pre-condition: the first AI lookup is in flight")

        vm.typed = "second query"
        vm.runSearch(client: mock)

        XCTAssertEqual(vm.aiState, .gated,
                       "New AI-gate spec: a NEW runSearch while an AI lookup is in flight cancels the AI task and " +
                           "re-gates — aiState must flip to .gated synchronously for the new query, not remain " +
                           ".loading on the stale first query.")
        XCTAssertEqual(vm.committedQuery, "second query")

        await releaseGate.open()
        try? await Task.sleep(for: .milliseconds(150))

        XCTAssertEqual(vm.aiState, .gated,
                       "The cancelled first aiLookup task must not resolve into .loaded after being superseded — " +
                           "Task.checkCancellation() after client.aiLookup(...) returns must throw, leaving " +
                           "aiState untouched at .gated for the new query. Catches a missing aiTask?.cancel() in " +
                           "runSearch, or a missing checkCancellation in executeAILookup.")
        XCTAssertEqual(mock.aiLookupCallCount, 1,
                       "Only the first explicit runAILookup call reached the client; the superseding runSearch " +
                           "does not itself trigger a new AI call.")
    }

    func test_clear_cancelsInFlightAILookupTask_resetsToIdle_andSuppressesStaleResult() async {
        let mock = MockFoodSearchClient()
        let entryGate = AsyncGate()
        let releaseGate = AsyncGate()
        mock.searchHandler = { _, _ in [] }
        mock.aiLookupHandler = { _ in
            await entryGate.open()
            await releaseGate.wait()
            return MockFoodSearchClient.makeProduct(
                source: "gemini", slug: "stale", name: "Stale", kcal: 100, protein: 1, fat: 1, carbs: 1
            )
        }
        let vm = SearchViewModel()
        vm.typed = "kale"
        vm.runSearch(client: mock)
        await pollUntil(timeout: 2.0) { !vm.searchLoading }
        vm.runAILookup(client: mock)
        await entryGate.wait()
        XCTAssertEqual(vm.aiState, .loading, "Pre-condition: AI lookup in flight before clear")

        vm.clear()

        XCTAssertEqual(vm.aiState, .idle,
                       "CLAUDE.md spec: clear() cancels tasks and resets aiState = .idle, even mid-flight.")

        await releaseGate.open()
        try? await Task.sleep(for: .milliseconds(150))

        XCTAssertEqual(vm.aiState, .idle,
                       "The cancelled AI task resolving after clear() must not resurrect a stale .loaded state — " +
                           "Task.checkCancellation() must throw, leaving aiState at .idle. " +
                           "Catches a missing aiTask?.cancel() inside clear().")
    }

    func test_runAILookup_validProduct_setsAIStateLoaded_withCorrectMapping() async {
        let mock = MockFoodSearchClient()
        mock.aiLookupHandler = { _ in
            MockFoodSearchClient.makeProduct(
                found: true,
                cached: false,
                source: "gemini",
                barcode: nil,
                slug: "gemini-burger",
                name: "Burger",
                brand: "Gemini",
                isLiquid: false,
                defaultServingG: 278,
                servingName: "1 serving",
                emoji: "🍔",
                kcal: 225,
                protein: 9.7,
                fat: 14.4,
                carbs: 13.7
            )
        }
        mock.searchHandler = { _, _ in [] }
        let vm = SearchViewModel()
        vm.typed = "burger"
        vm.runSearch(client: mock)
        await pollUntil(timeout: 2.0) { !vm.searchLoading }
        vm.runAILookup(client: mock)
        await pollUntil(timeout: 2.0) { vm.aiState != .loading }

        guard case let .loaded(food) = vm.aiState else {
            return XCTFail("aiState must be .loaded after a valid AI product; got \(vm.aiState)")
        }
        XCTAssertEqual(food.name, "Burger",
                       "makeAISelectedFood: name from product.name (catches product.name ?? query falling through to query)")
        XCTAssertEqual(food.brand, "Gemini",
                       "makeAISelectedFood: brand from product.brand (catches dropped brand)")
        XCTAssertEqual(food.emoji, "🍔",
                       "makeAISelectedFood: emoji from product.emoji — denormalization spec §6 (catches dropped emoji field)")
        XCTAssertEqual(food.servingName, "1 serving",
                       "makeAISelectedFood: servingName from product.servingName (catches dropped servingName)")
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

    func test_runAILookup_foundFalseProduct_setsAIStateLoaded_expectedFromSpec() async {
        let mock = MockFoodSearchClient()
        mock.searchHandler = { _, _ in [] }
        mock.aiLookupHandler = { _ in
            MockFoodSearchClient.makeProduct(
                found: false, source: "gemini", slug: "gemini-ghost", name: "Ghost Product",
                kcal: 150, protein: 5, fat: 5, carbs: 10
            )
        }
        let vm = SearchViewModel()
        vm.typed = "ghost query"

        vm.runSearch(client: mock)
        await pollUntil(timeout: 2.0) { !vm.searchLoading }
        vm.runAILookup(client: mock)
        await pollUntil(timeout: 2.0) { vm.aiState != .loading }

        guard case let .loaded(food) = vm.aiState else {
            return XCTFail(
                "FoodSearchEngine.executeAILookup: SearchViewModel builds its engine with aiRequiresFound: false, " +
                    "preserving the pre-refactor AddFood-search guard `guard let product` (never consulting " +
                    "`found`). A found:false product must still map to .loaded via makeAISelectedFood, exactly " +
                    "like a found:true product — got \(vm.aiState) instead. Catches the " +
                    "`!aiRequiresFound || product.found` guard being dropped/inverted so the AddFood path wrongly " +
                    "treats found:false as a miss."
            )
        }
        XCTAssertEqual(food.name, "Ghost Product",
                       "makeAISelectedFood still maps product.name through when found:false — proves the actual " +
                           "mock product reached the mapper rather than a stale/default SelectedFood being " +
                           "substituted.")
        XCTAssertEqual(food.source, .gemini,
                       "The found:false product's source still threads to .gemini — confirms the .loaded payload " +
                           "was built from this product, not a placeholder.")
    }

    func test_makeAISelectedFood_productImageURLNil_selectedFoodImageURLNil_perImageWiringSpec() throws {
        let product = MockFoodSearchClient.makeProduct(
            source: "gemini", slug: "gemini-burger", name: "Burger", imageURL: nil, kcal: 225
        )
        let selected = try XCTUnwrap(SearchViewModel.makeAISelectedFood(query: "burger", product: product))
        XCTAssertNil(
            selected.imageURL,
            "Task spec (image wiring): 'nil for Gemini/AI products' — a Gemini-resolved product carrying no " +
                "imageURL must not have one fabricated by makeAISelectedFood. " +
                "Catches: a placeholder image URL being defaulted in for AI results."
        )
    }

    func test_makeAISelectedFood_imageURL_passesThroughWhenPresent_perImageWiringSpec() throws {
        let product = MockFoodSearchClient.makeProduct(
            source: "zakaz",
            slug: "gemini-with-image",
            name: "Product With Image",
            imageURL: "https://caloriest-api.comeodore.services/v1/image/gemini-with-image",
            kcal: 100
        )
        let selected = try XCTUnwrap(SearchViewModel.makeAISelectedFood(query: "query", product: product))
        XCTAssertEqual(
            selected.imageURL,
            "https://caloriest-api.comeodore.services/v1/image/gemini-with-image",
            "Task spec (image wiring): makeAISelectedFood passes product.imageURL straight into " +
                "SelectedFood.imageURL exactly like emoji — a direct passthrough. " +
                "Catches: the field being dropped by the AI-path mapper."
        )
    }

    func test_runAILookup_rateLimitedError_setsAIStateRateLimited() async {
        let mock = MockFoodSearchClient()
        mock.aiLookupHandler = { _ in throw FoodSearchError.rateLimited }
        mock.searchHandler = { _, _ in [] }
        let vm = SearchViewModel()
        vm.typed = "pizza"
        vm.runSearch(client: mock)
        await pollUntil(timeout: 2.0) { !vm.searchLoading }
        vm.runAILookup(client: mock)
        await pollUntil(timeout: 2.0) { vm.aiState != .loading }
        XCTAssertEqual(vm.aiState, .rateLimited,
                       "SearchViewModel.executeAILookup: FoodSearchError.rateLimited → .rateLimited " +
                           "(spec: 'catch FoodSearchError.rateLimited { aiState = .rateLimited }'; " +
                           "catches generic catch-all swallowing .rateLimited before the specific clause)")
    }

    func test_runAILookup_proxyUnavailableError_setsAIStateFailed() async {
        let mock = MockFoodSearchClient()
        mock.aiLookupHandler = { _ in throw FoodSearchError.proxyUnavailable }
        mock.searchHandler = { _, _ in [] }
        let vm = SearchViewModel()
        vm.typed = "sandwich"
        vm.runSearch(client: mock)
        await pollUntil(timeout: 2.0) { !vm.searchLoading }
        vm.runAILookup(client: mock)
        await pollUntil(timeout: 2.0) { vm.aiState != .loading }
        XCTAssertEqual(vm.aiState, .failed,
                       "SearchViewModel.executeAILookup: non-rate-limited error → .failed " +
                           "(spec: 'catch { aiState = .failed }'; catches .rateLimited being returned for general errors)")
    }

    func test_runAILookup_cancellation_leavesStateAsLoading_doesNotSetFailed() async throws {
        let mock = MockFoodSearchClient()
        mock.aiLookupHandler = { _ in throw CancellationError() }
        mock.searchHandler = { _, _ in [] }
        let vm = SearchViewModel()
        vm.typed = "salad"
        vm.runSearch(client: mock)
        try await Task.sleep(for: .milliseconds(100))
        vm.runAILookup(client: mock)
        try await Task.sleep(for: .milliseconds(200))
        XCTAssertEqual(vm.aiState, .loading,
                       "New AI-gate spec: 'CancellationError → state left as-is'. runAILookup sets aiState = " +
                           ".loading synchronously; a CancellationError thrown by the client is caught silently " +
                           "and must not change that state. Catches the cancellation being forwarded into the " +
                           "generic error handler (which would flip aiState to .failed).")
    }

    func test_makeAISelectedFood_nilProductName_fallsBackToQuery() throws {
        try XCTContext.runActivity(named: "makeAISelectedFood: product.name nil → name falls back to query") { _ in
            let product = MockFoodSearchClient.makeProduct(
                found: true,
                source: "gemini",
                slug: "gemini-generic",
                name: "ValidName",
                brand: nil,
                emoji: nil,
                kcal: 100,
                protein: 2,
                fat: 2,
                carbs: 20
            )
            let productWithNilName = FoodProduct(
                found: product.found,
                cached: product.cached,
                source: product.source,
                barcode: product.barcode,
                slug: product.slug,
                name: nil,
                brand: product.brand,
                isLiquid: product.isLiquid,
                defaultServingG: product.defaultServingG,
                servingName: product.servingName,
                emoji: product.emoji,
                imageURL: product.imageURL,
                per100g: product.per100g
            )
            let selected = try XCTUnwrap(SearchViewModel.makeAISelectedFood(query: "fallback-query", product: productWithNilName))
            XCTAssertEqual(selected.name, "fallback-query",
                           "makeAISelectedFood: 'product.name ?? query' — nil name must fall back to query " +
                               "(catches ?? being wrong way around or query being dropped)")
        }
    }

    func test_clear_resetsAIStateToIdle() async {
        let mock = MockFoodSearchClient()
        mock.aiLookupHandler = { _ in nil }
        mock.searchHandler = { _, _ in [] }
        let vm = SearchViewModel()
        vm.typed = "test"
        vm.runSearch(client: mock)
        await pollUntil(timeout: 2.0) { !vm.searchLoading }
        vm.runAILookup(client: mock)
        await pollUntil(timeout: 2.0) { vm.aiState == .notFound }
        XCTAssertEqual(vm.aiState, .notFound, "Pre-condition: aiState is .notFound before clear")

        vm.clear()

        XCTAssertEqual(vm.aiState, .idle,
                       "SearchViewModel.clear: aiState must reset to .idle on clear " +
                           "(catches clear() not resetting aiState, leaving stale AI result visible on next search)")
    }

    func test_runSearch_warmsFirstEightImageURLs_withDeadlinePoint6() async throws {
        let mock = MockFoodSearchClient()
        let warmer = MockFoodImageWarmer()
        let hits = (1...10).map { i in
            MockFoodSearchClient.makeHit(slug: "slug-\(i)", name: "Food \(i)", imageURL: "https://x.test/\(i).jpg")
        }
        mock.searchHandler = { _, _ in hits }
        let vm = SearchViewModel(imageWarmer: warmer)
        vm.typed = "food"
        vm.runSearch(client: mock)
        await pollUntil(timeout: 2.0) { !vm.searchLoading }

        XCTAssertEqual(warmer.callCount, 1,
                       "Task spec: runSearch must warm exactly once per successful search.")
        let expectedURLs = try (1...8).map { i in try XCTUnwrap(URL(string: "https://x.test/\(i).jpg")) }
        XCTAssertEqual(warmer.lastURLs, expectedURLs,
                       "Task spec: 'warm(urls: first-8 image URLs of hits, deadline: 0.6)' — with 10 hits, " +
                           "exactly hits 1-8's URLs, in order, must be warmed. Catches wrong limit (e.g. all 10, " +
                           "or 7) and catches passing an unrelated/reordered URL set.")
        XCTAssertEqual(warmer.lastDeadline, 0.6,
                       "Task spec: the warm deadline is a fixed 0.6s. Catches a wrong literal or a dropped parameter.")
        XCTAssertEqual(vm.remoteResults.count, 10,
                       "All 10 hits still publish to remoteResults regardless of the 8-URL warm cap.")
    }

    func test_runSearch_hitsWithoutImageURL_excludedFromWarmList_butAllStillPublished() async throws {
        let mock = MockFoodSearchClient()
        let warmer = MockFoodImageWarmer()
        let hits = [
            MockFoodSearchClient.makeHit(slug: "no-image", name: "No Image", imageURL: nil),
            MockFoodSearchClient.makeHit(slug: "has-image", name: "Has Image", imageURL: "https://x.test/img.jpg"),
            MockFoodSearchClient.makeHit(slug: "blank-image", name: "Blank Image", imageURL: "   ")
        ]
        mock.searchHandler = { _, _ in hits }
        let vm = SearchViewModel(imageWarmer: warmer)
        vm.typed = "mixed"
        vm.runSearch(client: mock)
        await pollUntil(timeout: 2.0) { !vm.searchLoading }

        XCTAssertEqual(warmer.lastURLs, try [XCTUnwrap(URL(string: "https://x.test/img.jpg"))],
                       "Task spec: a hit with a nil or whitespace-only imageURL contributes nothing to the warm " +
                           "list, while a hit with a real imageURL does. Catches the exclusion being applied " +
                           "backwards or all-or-nothing.")
        XCTAssertEqual(vm.remoteResults.count, 3,
                       "Task spec: publishing is unaffected by which hits have images — all 3 hits land in " +
                           "remoteResults even though only 1 had an image to warm. Catches a bug that filters " +
                           "published results down to only image-bearing hits.")
    }

    func test_runSearch_emptyResults_stillCallsWarmer_withEmptyURLs() async {
        let mock = MockFoodSearchClient()
        let warmer = MockFoodImageWarmer()
        mock.searchHandler = { _, _ in [] }
        let vm = SearchViewModel(imageWarmer: warmer)
        vm.typed = "nothing"
        vm.runSearch(client: mock)
        await pollUntil(timeout: 2.0) { !vm.searchLoading }

        XCTAssertEqual(warmer.callCount, 1,
                       "Task spec: 'on successful client.search, the VM awaits warm(...)' unconditionally on the " +
                           "success path — even a zero-hit result must still call warm (with an empty URL list), " +
                           "not skip the gate. Catches a guard on !hits.isEmpty around the warm call.")
        XCTAssertEqual(warmer.lastURLs, [],
                       "An empty hit list warms an empty URL list, not a stale/previous value.")
    }

    func test_runSearch_doesNotPublishResults_whileWarmerPending() async {
        let mock = MockFoodSearchClient()
        let warmer = MockFoodImageWarmer()
        let entryGate = AsyncGate()
        let releaseGate = AsyncGate()
        warmer.warmHandler = { _, _ in
            await entryGate.open()
            await releaseGate.wait()
        }
        mock.searchHandler = { _, _ in
            [MockFoodSearchClient.makeHit(slug: "gated", name: "Gated Food", imageURL: "https://x.test/gated.jpg")]
        }
        let vm = SearchViewModel(imageWarmer: warmer)
        vm.typed = "gated"
        vm.runSearch(client: mock)

        await entryGate.wait()

        XCTAssertTrue(vm.searchLoading,
                      "Task spec: 'the VM awaits warm(...) BEFORE ... flipping searchLoading = false' — while " +
                          "the warmer is still pending, searchLoading must still be true. Catches " +
                          "publish-before-warm reordering.")
        XCTAssertTrue(vm.remoteResults.isEmpty,
                      "Task spec: remoteResults must stay empty while the warmer has not yet resolved. Catches " +
                          "publishing remoteResults before awaiting warm.")

        await releaseGate.open()
        await pollUntil(timeout: 2.0) { !vm.searchLoading }

        XCTAssertEqual(vm.remoteResults.map(\.slug), ["gated"],
                       "Task spec: once the warmer resolves, the search results DO publish.")
    }

    func test_runSearch_errorPath_neverCallsWarmer() async {
        let mock = MockFoodSearchClient()
        let warmer = MockFoodImageWarmer()
        mock.searchHandler = { _, _ in throw FoodSearchError.offline }
        let vm = SearchViewModel(imageWarmer: warmer)
        vm.typed = "offline-query"
        vm.runSearch(client: mock)
        await pollUntil(timeout: 2.0) { vm.searchError != nil }

        XCTAssertEqual(warmer.callCount, 0,
                       "Task spec: 'error paths ... do not change' — when client.search throws, warm must never " +
                           "be called; the guard is 'on successful client.search'. Catches warm being called " +
                           "unconditionally before the throwing call is checked.")
    }

    func test_runSearch_cancellationWhileWarmerPending_suppressesPublish() async {
        let mock = MockFoodSearchClient()
        let warmer = MockFoodImageWarmer()
        let entryGate = AsyncGate()
        let releaseGate = AsyncGate()
        warmer.warmHandler = { _, _ in
            await entryGate.open()
            await releaseGate.wait()
        }
        mock.searchHandler = { _, _ in
            [MockFoodSearchClient.makeHit(slug: "should-not-publish", name: "Should Not Publish",
                                          imageURL: "https://x.test/x.jpg")]
        }
        let vm = SearchViewModel(imageWarmer: warmer)
        vm.typed = "cancel-me"
        vm.runSearch(client: mock)

        await entryGate.wait()
        vm.clear()
        await releaseGate.open()

        try? await Task.sleep(for: .milliseconds(150))

        XCTAssertTrue(vm.remoteResults.isEmpty,
                      "Task spec: 'cancellation between warm and publish suppresses publishing' — clear() " +
                          "cancels the in-flight search task while it is suspended inside warm(); once warm() " +
                          "resumes, the post-warm Task.checkCancellation() must throw and the cancelled task " +
                          "must NOT overwrite remoteResults with the stale hit it fetched before cancellation. " +
                          "Catches a missing/removed second checkCancellation() call after the warm() await.")
        XCTAssertEqual(warmer.callCount, 1,
                       "Sanity: warm was entered exactly once for the cancelled task (clear() does not " +
                           "retrigger a second search).")
    }

    func test_makeInstantSelectedFood_nilSource_returnsNil_silently() {
        let hit = MockFoodSearchClient.makeHit(
            slug: "instant-nil-source", kcal100: 100, protein100: 5, fat100: 3, carbs100: 15, source: nil
        )
        let selected = SearchViewModel.makeInstantSelectedFood(hit: hit)
        XCTAssertNil(selected,
                     "Task spec: makeInstantSelectedFood must return nil (silently) when hit.source == nil — " +
                         "a hit that carries no source string can't be instantly promoted to a SelectedFood. " +
                         "Catches a fallback that fabricates a default FoodSource instead of failing the pick.")
    }

    func test_makeInstantSelectedFood_invalidSourceString_returnsNil() {
        let hit = MockFoodSearchClient.makeHit(
            slug: "instant-legacy-source", kcal100: 100, protein100: 5, fat100: 3, carbs100: 15, source: "tk"
        )
        let selected = SearchViewModel.makeInstantSelectedFood(hit: hit)
        XCTAssertNil(selected,
                     "Task spec: an unparseable source string (e.g. the historical 'tk', not in " +
                         "userCreated|zakaz|silpo|off|gemini) must return nil rather than threading the legacy " +
                         "string through or defaulting to a valid FoodSource case.")
    }

    func test_makeInstantSelectedFood_nilKcal100_returnsNil() {
        let hit = MockFoodSearchClient.makeHit(
            slug: "instant-nil-kcal", kcal100: nil, protein100: 5, fat100: 3, carbs100: 15, source: "zakaz"
        )
        let selected = SearchViewModel.makeInstantSelectedFood(hit: hit)
        XCTAssertNil(selected,
                     "CLAUDE.md §0 honest-numbers rule: a hit missing kcal100 must not be instantly promoted — " +
                         "never fabricate a 0-kcal row. Catches the kcal guard being dropped or defaulted to 0.")
    }

    func test_makeInstantSelectedFood_nilProtein100_returnsNil() {
        let hit = MockFoodSearchClient.makeHit(
            slug: "instant-nil-protein", kcal100: 100, protein100: nil, fat100: 3, carbs100: 15, source: "zakaz"
        )
        let selected = SearchViewModel.makeInstantSelectedFood(hit: hit)
        XCTAssertNil(selected,
                     "CLAUDE.md §0 honest-numbers rule: a hit missing protein100 must not be instantly promoted — " +
                         "never fabricate a macro. Catches the protein guard being dropped or defaulted to 0, " +
                         "which would silently zero-fill a real macro value.")
    }

    func test_makeInstantSelectedFood_nilFat100_returnsNil() {
        let hit = MockFoodSearchClient.makeHit(
            slug: "instant-nil-fat", kcal100: 100, protein100: 5, fat100: nil, carbs100: 15, source: "zakaz"
        )
        let selected = SearchViewModel.makeInstantSelectedFood(hit: hit)
        XCTAssertNil(selected,
                     "CLAUDE.md §0 honest-numbers rule: a hit missing fat100 must not be instantly promoted. " +
                         "Catches the fat guard being dropped or defaulted to 0.")
    }

    func test_makeInstantSelectedFood_nilCarbs100_returnsNil() {
        let hit = MockFoodSearchClient.makeHit(
            slug: "instant-nil-carbs", kcal100: 100, protein100: 5, fat100: 3, carbs100: nil, source: "zakaz"
        )
        let selected = SearchViewModel.makeInstantSelectedFood(hit: hit)
        XCTAssertNil(selected,
                     "CLAUDE.md §0 honest-numbers rule: a hit missing carbs100 must not be instantly promoted. " +
                         "Catches the carbs guard being dropped or defaulted to 0.")
    }

    func test_makeInstantSelectedFood_nilIsLiquid_defaultsToFalse() {
        let hit = FoodSearchHit(
            slug: "instant-nil-isliquid", name: "Nil isLiquid Product", brand: nil,
            kcal100: 100, protein100: 5, fat100: 3, carbs100: 15,
            isLiquid: nil, defaultServingG: nil, source: "zakaz", imageURL: nil
        )
        let selected = SearchViewModel.makeInstantSelectedFood(hit: hit)
        let food = selected
        XCTAssertEqual(food?.isLiquid, false,
                       "Task spec: SelectedFood.isLiquid == hit.isLiquid ?? false — a hit with no isLiquid key " +
                           "must default to false, not crash or default to true. " +
                           "Catches the ?? being dropped or flipped to ?? true.")
    }

    func test_makeInstantSelectedFood_happyPath_returnsFullyPopulatedSelectedFood_expectedFromSpec() throws {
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
                                 "Task spec: a hit with a valid source and all four per-100g macros present must " +
                                     "produce a non-nil SelectedFood.")

        XCTAssertEqual(food.name, "Молоко 1% Галичина",
                       "Task spec: SelectedFood.name comes straight from hit.name.")
        XCTAssertEqual(food.brand, "Галичина",
                       "Task spec: SelectedFood.brand comes straight from hit.brand.")
        XCTAssertEqual(food.per100g.kcal, 38.0, accuracy: 0.001,
                       "Task spec: per100g == CachedMacros(kcal: hit.kcal100, ...).")
        XCTAssertEqual(food.per100g.p, 3.2, accuracy: 0.001,
                       "Task spec: per100g.p == hit.protein100. Catches a protein/fat field swap.")
        XCTAssertEqual(food.per100g.f, 1.0, accuracy: 0.001,
                       "Task spec: per100g.f == hit.fat100.")
        XCTAssertEqual(food.per100g.c, 4.7, accuracy: 0.001,
                       "Task spec: per100g.c == hit.carbs100.")
        XCTAssertNil(food.defaultServingG,
                     "Task spec: defaultServingG == nil for an instant pick — no /v1/product round trip happened " +
                         "to learn a serving size.")
        XCTAssertNil(food.servingName,
                     "Task spec: servingName == nil for an instant pick.")
        XCTAssertNil(food.emoji,
                     "Task spec: emoji == nil for an instant pick — search hits carry no emoji field at all.")
        XCTAssertEqual(
            food.imageURL,
            "https://caloriest-api.comeodore.services/v1/image/moloko-1-galichyna",
            "Task spec: imageURL is the stable proxy form FoodImageCachePolicy.proxyImageURL(slug: hit.slug) — " +
                "built from hit.slug, NOT hit.imageURL (which here points at a different retailer CDN URL to " +
                "isolate this). Catches the mapper passing hit.imageURL straight through instead of computing " +
                "the proxy-stable form."
        )
        XCTAssertTrue(food.isLiquid,
                      "Task spec: isLiquid == hit.isLiquid ?? false — a true hit.isLiquid must thread through as true.")
        XCTAssertEqual(food.source, .zakaz,
                       "Task spec: source == the FoodSource parsed from hit.source (\"zakaz\").")
        guard case let .remote(slug, barcode) = food.provenance else {
            return XCTFail("Task spec: provenance must be .remote; got \(food.provenance)")
        }
        XCTAssertEqual(slug, "moloko-1-galichyna",
                       "Task spec: provenance == .remote(slug: hit.slug, barcode: nil).")
        XCTAssertNil(barcode,
                     "Task spec: provenance carries barcode: nil — /v1/search items never carry a barcode.")
    }

    func test_makeInstantSelectedFood_defaultServingG_threadsFromHit_expectedFromSpec() throws {
        let hit = MockFoodSearchClient.makeHit(
            slug: "schweppes-tonic-330", name: "Schweppes Тонік", brand: "Schweppes",
            kcal100: 34, protein100: 0, fat100: 0, carbs100: 8.4,
            isLiquid: true, defaultServingG: 330, source: "zakaz"
        )

        let food = try XCTUnwrap(
            SearchViewModel.makeInstantSelectedFood(hit: hit),
            "Task spec: a hit with a valid source and all four per-100g macros present must instantly promote."
        )

        XCTAssertEqual(food.defaultServingG ?? -1, 330, accuracy: 0.001,
                       "Task spec §2: makeInstantSelectedFood must thread hit.defaultServingG straight into " +
                           "SelectedFood.defaultServingG (was hardcoded nil) — a 330ml Schweppes can must prefill " +
                           "the AddFoodSheet portion picker at 330g instead of the 100g default " +
                           "(CLAUDE.md AddFoodSheet spec: clamp(defaultServingG ?? 100)). " +
                           "Catches the field being dropped back to a hardcoded nil.")
    }

    func test_makeInstantSelectedFood_nilDefaultServingG_staysNil_expectedFromSpec() throws {
        let hit = MockFoodSearchClient.makeHit(
            slug: "moloko-950-bottle", name: "Молоко 950мл",
            kcal100: 60, protein100: 3, fat100: 3.2, carbs100: 4.7,
            isLiquid: true, defaultServingG: nil, source: "zakaz"
        )

        let food = try XCTUnwrap(SearchViewModel.makeInstantSelectedFood(hit: hit))

        XCTAssertNil(food.defaultServingG,
                     "Task spec §2: a hit carrying no defaultServingG (e.g. a multi-serving 950ml bottle the proxy " +
                         "omits it for) must thread through as nil — the portion picker falls back to its own " +
                         "?? 100 default downstream. Catches a substituted non-nil fallback at this layer.")
    }

    func test_makeEnrichedSelectedFood_provenance_pinsHitSlug_andThreadsProductBarcode_expectedFromSpec() throws {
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
            "Task spec: makeEnrichedSelectedFood must return a SelectedFood for a found product with a valid source."
        )

        guard case let .remote(slug, barcode) = food.provenance else {
            return XCTFail("Task spec: provenance must be .remote; got \(food.provenance)")
        }
        XCTAssertEqual(slug, "hit-slug-a",
                       "Task spec: makeEnrichedSelectedFood PINS provenance slug to hit.slug even when " +
                           "product.slug ('product-slug-b') differs — unlike the long-standing makeSelectedFood, " +
                           "which prefers product.slug ?? hit.slug. Catches the enriched path falling back to " +
                           "the old product-slug-preferring behaviour.")
        XCTAssertEqual(barcode, "4820000000099",
                       "Task spec: barcode comes from product.barcode on the enriched path.")
    }

    func test_makeEnrichedSelectedFood_incompletePer100g_carbsNil_returnsNil_expectedFromSpec() {
        let hit = MockFoodSearchClient.makeHit(slug: "hit-slug-enrich", name: "Hit Name", source: "zakaz")
        let base = MockFoodSearchClient.makeProduct(
            source: "zakaz", slug: "enriched-incomplete-carbs", name: "Incomplete Carbs Product",
            kcal: 80, protein: 3, fat: 2, carbs: 15
        )
        let product = FoodProduct(
            found: base.found, cached: base.cached, source: base.source, barcode: base.barcode,
            slug: base.slug, name: base.name, brand: base.brand, isLiquid: base.isLiquid,
            defaultServingG: base.defaultServingG, servingName: base.servingName, emoji: base.emoji,
            imageURL: base.imageURL,
            per100g: ProxyMacros(kcal: base.per100g.kcal, protein: base.per100g.protein, fat: base.per100g.fat, carbs: nil)
        )

        let selected = SearchViewModel.makeEnrichedSelectedFood(hit: hit, product: product)

        XCTAssertNil(selected,
                     "CLAUDE.md honest-numbers rule: ProxyMacros.complete requires ALL FOUR per100g fields " +
                         "non-nil — an enriched product missing carbs must be dropped rather than promoted with a " +
                         "fabricated 0g carbs. " +
                         "Mutant: a guard that checks kcal/protein/fat but forgets carbs would let this through.")
    }

    func test_makeEnrichedSelectedFood_defaultServingG_fallsBackToHit_whenProductServingNil_expectedFromSpec() throws {
        let hit = MockFoodSearchClient.makeHit(
            slug: "off-fallback-hit", name: "Coca-Cola 330ml", defaultServingG: 330, source: "zakaz"
        )
        let product = MockFoodSearchClient.makeProduct(
            source: "off", slug: "off-fallback-hit", name: "Coca-Cola", defaultServingG: nil,
            kcal: 42, protein: 0, fat: 0, carbs: 10.6
        )

        let food = try XCTUnwrap(
            SearchViewModel.makeEnrichedSelectedFood(hit: hit, product: product),
            "Task spec: makeEnrichedSelectedFood must return a SelectedFood for a found product with a valid source."
        )

        XCTAssertEqual(food.defaultServingG ?? -1, 330, accuracy: 0.001,
                       "Task spec: the background /v1/product enrichment may fall back zakaz→Open Food Facts; an " +
                           "OFF payload carries NO serving (defaultServingG null). The enrich in-place replace " +
                           "must never downgrade a serving the search hit already delivered — " +
                           "'defaultServingG: product.defaultServingG ?? hit.defaultServingG', mirroring the " +
                           "adjacent name/brand/isLiquid ?? fallbacks. Catches a regression back to product-only " +
                           "(bare `product.defaultServingG`), which would silently drop the 330ml serving to nil.")
    }

    func test_makeSelectedFood_defaultServingG_productWins_whenPresent_expectedFromSpec() throws {
        let hit = MockFoodSearchClient.makeHit(
            slug: "serving-conflict", name: "Milk Carton", defaultServingG: 330, source: "zakaz"
        )
        let product = MockFoodSearchClient.makeProduct(
            source: "zakaz", slug: "serving-conflict", name: "Milk Carton", defaultServingG: 250,
            kcal: 61, protein: 3.2, fat: 3.5, carbs: 4.8
        )

        let food = try XCTUnwrap(SearchViewModel.makeSelectedFood(hit: hit, product: product))

        XCTAssertEqual(food.defaultServingG ?? -1, 250, accuracy: 0.001,
                       "Task spec: when the enrichment DOES carry a serving size, the product value must win over " +
                           "the hit's stale one — 'product.defaultServingG ?? hit.defaultServingG' resolves to the " +
                           "non-nil product value (250), not the hit's 330. Catches the ?? being reversed to " +
                           "'hit.defaultServingG ?? product.defaultServingG'.")
    }

    func test_cartItemId_instantAndEnriched_matchForSameHit_evenWhenProductSlugDiffers_expectedFromSpec() throws {
        let hit = MockFoodSearchClient.makeHit(
            slug: "hit-slug-a", name: "Hit Name", kcal100: 100, protein100: 5, fat100: 3, carbs100: 10, source: "zakaz"
        )
        let instant = try XCTUnwrap(SearchViewModel.makeInstantSelectedFood(hit: hit))
        let product = MockFoodSearchClient.makeProduct(
            source: "zakaz", barcode: nil, slug: "product-slug-b", name: "Enriched Name",
            kcal: 150, protein: 6, fat: 4, carbs: 12
        )
        let enriched = try XCTUnwrap(SearchViewModel.makeEnrichedSelectedFood(hit: hit, product: product))

        let instantItem = CartItem.food(instant)
        let enrichedItem = CartItem.food(enriched)

        XCTAssertEqual(
            instantItem.id, enrichedItem.id,
            "Task spec: 'CartItem.food(instant).id == CartItem.food(enriched).id for the same hit (remote " +
                "CartItem id == \"food.remote.{provenance slug}\") even when product.slug differs' — the instant " +
                "pick and its later enrichment must resolve to the SAME cart identity so " +
                "CartItem.replacing(_:id:with:) finds the row to upgrade in place instead of duplicating it. " +
                "Catches the enriched path using product.slug for provenance, which would break this invariant."
        )
        XCTAssertEqual(instantItem.id, "food.remote.hit-slug-a",
                       "Sanity: the shared id is keyed on hit.slug, not product.slug.")
    }
}
